using System;
using System.Collections.Generic;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;

namespace Evergrove.Core
{
    /// <summary>Where the player's choice, install id and unsent queue live between launches.</summary>
    public interface ITelemetryStore
    {
        /// <summary>The saved JSON text, or null when nothing is stored.</summary>
        string Load();
        void Save(string json);
    }

    /// <summary>Build-time configuration. Missing or invalid values make the client a silent no-op.</summary>
    public sealed class TelemetryConfig
    {
        public string Endpoint = "";
        public string Key = "";
        public string Kid = "v1";
        public string App = "";
        public string Environment = "production";
        public string Platform = "other";
        public string Version = "";
        public string Os = "";
        public string Device = "";
        public string Locale = "";
        /// <summary>"default_on" (owner decision 2026-12-19): on at first launch, the Settings switch turns it
        /// off and the choice is kept. "opt_in": off until SetConsent(true).</summary>
        public string Policy = TelemetryClient.DefaultOn;
    }

    /// <summary>One prepared request body, between PrepareBatch and FinishFlight.</summary>
    public sealed class TelemetryBatch
    {
        public List<string> Ids = new List<string>();
        public byte[] Clear = new byte[0];
        public int Generation;
    }

    internal sealed class TelemetryEvent
    {
        public string Id = "";
        public string InstallId = "";
        public string SessionId = "";
        public string Name = "";
        public long OccurredAt;
        public List<KeyValuePair<string, object>> Props = new List<KeyValuePair<string, object>>();
    }

    /// <summary>
    /// First-party usage telemetry for the factory service. Pure C#: no UnityEngine, no network, so every
    /// rule is tested with .NET 8 and the Unity layer only supplies storage, a clock and HTTP.
    ///
    /// Contract (telemetry repo, sdk/NATIVE.md; same rules as shared/foundry-telemetry/telemetry_core.gd):
    /// policy "default_on" (the default, owner decision 2026-12-19) starts on at the first launch of a
    /// configured build with a new random install id and first_open; SetConsent(false) from the Settings
    /// switch clears the queue and install id, records the opt-out (kept across launches) and ignores
    /// in-flight responses; SetConsent(true) starts again with a new install id. Policy "opt_in" is off
    /// until SetConsent(true). A missing or invalid config is a silent no-op that stores nothing. Random
    /// install, session and event UUIDs and no hardware, advertising, IP or user-agent data; allowlisted
    /// event names and property keys with bounded values; queue bounded to 500 events and 256 KiB, events
    /// older than 7 days pruned, event ids stable across retries; the game never waits (callers
    /// PrepareBatch, then Seal and send asynchronously).
    /// </summary>
    public sealed class TelemetryClient
    {
        public const long DayMs = 86400000L;
        public const int MaxEvents = 500;
        public const int MaxQueueBytes = 262144;
        public const long MaxAgeMs = 7 * DayMs;
        public const int MaxBatch = 25;
        public const int MaxProps = 8;
        public const string SdkVersion = "csharp-1.0.0";
        public const string DefaultOn = "default_on";
        public const string OptIn = "opt_in";
        private const int SendDelayMs = 3000;
        private const int SendJitterMs = 2000;

        private static readonly string[] Platforms = { "ios", "android", "macos", "windows", "linux", "web", "other" };
        private static readonly string[] Environments = { "production", "development", "staging" };
        private static readonly string[] Policies = { DefaultOn, OptIn };

        /// <summary>Property keys a game may send. Money and transaction keys are left out on purpose.</summary>
        public static readonly string[] AllowedProps =
        {
            "feature", "level", "duration_seconds", "duration_ms", "error_code", "source",
            "achievement", "result", "reason", "step", "dropped_count",
        };
        private static readonly string[] NumericProps = { "level", "duration_seconds", "duration_ms", "step", "dropped_count" };

        /// <summary>Coarse game events that may be tracked. Lifecycle events come from this class only.</summary>
        public static readonly string[] DefaultEvents =
        {
            "level_start", "level_complete", "puzzle_start", "puzzle_complete", "hint_used",
            "feature_used", "achievement_unlocked", "daily_complete", "tutorial_complete",
        };

        private readonly TelemetryConfig cfg;
        private readonly ITelemetryStore store;
        private readonly Func<long> now;
        private readonly Func<string> newUuid;
        private readonly Func<double> random;
        private readonly Func<byte[]> newNonce;
        private readonly HashSet<string> allowed = new HashSet<string>(StringComparer.Ordinal);
        private readonly bool configured;

        private bool consent;
        private bool optedOut;
        private string installId = "";
        private List<TelemetryEvent> queue = new List<TelemetryEvent>();
        private string sessionId = "";
        private bool active;
        private string activeDay = "";
        private long startedMs;
        private bool inFlight;
        private long retryAt;
        private int failures;
        private int losses;
        private long dueAt;
        private int generation;

        public TelemetryClient(TelemetryConfig config, ITelemetryStore telemetryStore,
            Func<long> nowMs = null, Func<string> uuid = null, Func<double> rand = null, Func<byte[]> nonce = null)
        {
            cfg = config ?? new TelemetryConfig();
            store = telemetryStore;
            now = nowMs ?? DefaultNow;
            newUuid = uuid ?? DefaultUuid;
            random = rand ?? DefaultRandom;
            newNonce = nonce ?? DefaultNonce;
            foreach (string name in DefaultEvents) allowed.Add(name);
            configured = ConfigOk();
            // First launch (or an unreadable file) under the default-on policy: turn on, no prompt.
            if (configured && !Load() && cfg.Policy == DefaultOn) TurnOn();
        }

        /// <summary>True when build-time configuration is present and valid. False: everything is a no-op.</summary>
        public bool Available { get { return configured; } }
        public bool Consent { get { return configured && consent; } }
        /// <summary>True when the player switched telemetry off. Stored, so it outlives restarts.</summary>
        public bool OptedOut { get { return configured && optedOut; } }
        public int Pending { get { return queue.Count; } }
        public int Generation { get { return generation; } }
        public string EndpointUrl { get { return cfg.Endpoint.TrimEnd('/') + "/v1/ingest"; } }

        /// <summary>Shown only through an explicit privacy action; never log it or send it to support.</summary>
        public string InstallIdForPrivacy { get { return Consent ? installId : ""; } }

        public void AllowEvents(IEnumerable<string> names)
        {
            foreach (string name in names) if (NameOk(name)) allowed.Add(name);
        }

        public void SetConsent(bool on)
        {
            if (!configured) return;
            if (on)
            {
                if (Consent) return;
                TurnOn();
            }
            else
            {
                generation++;
                consent = false;
                optedOut = true; // remember the choice; no id and no events stay on disk
                installId = "";
                queue = new List<TelemetryEvent>();
                sessionId = "";
                active = false;
                activeDay = "";
                inFlight = false;
                retryAt = 0;
                failures = 0;
                losses = 0;
                dueAt = 0;
                Save();
            }
        }

        public void Foreground()
        {
            if (!Consent || active) return;
            active = true;
            startedMs = now();
            sessionId = newUuid();
            activeDay = UtcDay(startedMs);
            Enqueue("session_start", new List<KeyValuePair<string, object>>());
        }

        /// <summary>Call about once a minute while open. Emits active_day when the UTC day rolls over.</summary>
        public void Heartbeat()
        {
            if (!Consent || !active) return;
            string today = UtcDay(now());
            if (today == activeDay) return;
            activeDay = today;
            Enqueue("active_day", new List<KeyValuePair<string, object>>());
        }

        public void Background()
        {
            if (!Consent || !active) return;
            long t = now();
            active = false;
            var props = new List<KeyValuePair<string, object>>();
            props.Add(new KeyValuePair<string, object>("duration_seconds", Math.Max(0L, (long)Math.Round((t - startedMs) / 1000.0))));
            Enqueue("session_end", props);
            sessionId = "";
            dueAt = t;
        }

        /// <summary>Records an allowlisted game event. True when it was queued.</summary>
        public bool Track(string name, IDictionary<string, object> props = null)
        {
            if (!Consent || !NameOk(name) || !allowed.Contains(name)) return false;
            Enqueue(name, CleanProps(props));
            return true;
        }

        /// <summary>Milliseconds until the next send attempt, or -1 when nothing needs scheduling.</summary>
        public long NextDelayMs()
        {
            if (!Consent || inFlight || queue.Count == 0) return -1;
            return Math.Max(0L, Math.Max(dueAt, retryAt) - now());
        }

        /// <summary>
        /// Step one (cheap): the next batch of at most 25 events, or null when nothing may be sent now.
        /// Marks a request in flight until FinishFlight or AbortFlight.
        /// </summary>
        public TelemetryBatch PrepareBatch()
        {
            if (!Consent || inFlight) return null;
            long t = now();
            if (t < retryAt) return null;
            Prune(t);
            if (queue.Count == 0) { Save(); return null; }
            if (losses > 0 && active)
            {
                int count = losses;
                losses = 0;
                var props = new List<KeyValuePair<string, object>>();
                props.Add(new KeyValuePair<string, object>("dropped_count", (long)count));
                Enqueue("telemetry_queue_loss", props);
            }
            int take = Math.Min(MaxBatch, queue.Count);
            byte[] clear = ClearBytes(queue.GetRange(0, take));
            while (take > 1 && clear.Length > TelemetryEnvelope.MaxClearBytes)
            {
                take--;
                clear = ClearBytes(queue.GetRange(0, take));
            }
            if (clear.Length > TelemetryEnvelope.MaxClearBytes)
            {
                queue.RemoveAt(0);
                losses++;
                Save();
                return null;
            }
            var batch = new TelemetryBatch { Clear = clear, Generation = generation };
            for (int i = 0; i < take; i++) batch.Ids.Add(queue[i].Id);
            inFlight = true;
            return batch;
        }

        /// <summary>Step two: encrypt a prepared batch. Null when the credentials are invalid.</summary>
        public string Seal(TelemetryBatch batch)
        {
            return TelemetryEnvelope.Build(batch.Clear, cfg.Key, cfg.Kid, newNonce());
        }

        /// <summary>Step three: apply the HTTP outcome. Status 0 means the request never completed.</summary>
        public void FinishFlight(TelemetryBatch batch, int status, string retryAfter = null, string body = null)
        {
            inFlight = false;
            if (batch == null || batch.Generation != generation || !Consent) return; // consent changed meanwhile
            long t = now();
            if (status == 202)
            {
                losses += Math.Min(batch.Ids.Count, RejectedCount(body));
                Drop(batch.Ids);
                failures = 0;
                retryAt = 0;
                dueAt = queue.Count == 0 ? 0 : t + 1000;
            }
            else if (status == 400 || status == 413 || status == 415)
            {
                losses += batch.Ids.Count; // permanent batch error: retrying would only repeat it
                Drop(batch.Ids);
                failures = 0;
                retryAt = 0;
                dueAt = queue.Count == 0 ? 0 : t + 1000;
            }
            else if (status == 429)
            {
                retryAt = t + RetryAfterMs(retryAfter, 60);
                dueAt = retryAt;
            }
            else
            {
                failures++;
                long backoff = Math.Min(3600000L, 1000L << Math.Min(failures, 12));
                retryAt = t + Math.Max(backoff + (long)(random() * 1000.0), RetryAfterMs(retryAfter, 0));
                dueAt = retryAt;
            }
            Save();
        }

        public void AbortFlight(TelemetryBatch batch)
        {
            FinishFlight(batch, 0);
        }

        // ---- internals -------------------------------------------------------------------------

        private void TurnOn()
        {
            consent = true;
            optedOut = false;
            installId = newUuid();
            queue = new List<TelemetryEvent>();
            Enqueue("first_open", new List<KeyValuePair<string, object>>());
        }

        private bool ConfigOk()
        {
            if (cfg.Endpoint == null || !cfg.Endpoint.StartsWith("https://", StringComparison.Ordinal) || cfg.Endpoint.Length < 12) return false;
            if (!TelemetryEnvelope.ValidCredentials(cfg.Key, cfg.Kid)) return false;
            if (!AppOk(cfg.App)) return false;
            return Array.IndexOf(Environments, cfg.Environment) >= 0 && Array.IndexOf(Platforms, cfg.Platform) >= 0 &&
                   Array.IndexOf(Policies, cfg.Policy) >= 0;
        }

        private static bool AppOk(string app)
        {
            if (string.IsNullOrEmpty(app) || app.Length > 128) return false;
            for (int i = 0; i < app.Length; i++)
            {
                char c = app[i];
                bool alnum = (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9');
                if (!(alnum || (i > 0 && (c == '.' || c == '_' || c == '-')))) return false;
            }
            return true;
        }

        /// <summary>[A-Za-z0-9][A-Za-z0-9_.-]{0,63}, the service's bounded identifier rule.</summary>
        internal static bool NameOk(string s)
        {
            if (string.IsNullOrEmpty(s) || s.Length > 64) return false;
            for (int i = 0; i < s.Length; i++)
            {
                char c = s[i];
                bool alnum = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9');
                if (!(alnum || (i > 0 && (c == '_' || c == '.' || c == '-')))) return false;
            }
            return true;
        }

        private static bool LocaleOk(string s)
        {
            if (string.IsNullOrEmpty(s) || s.Length > 24) return false;
            foreach (char c in s)
                if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '-')) return false;
            return true;
        }

        private static bool IsUuid(string s)
        {
            if (s == null || s.Length != 36) return false;
            for (int i = 0; i < 36; i++)
            {
                char c = s[i];
                if (i == 8 || i == 13 || i == 18 || i == 23) { if (c != '-') return false; continue; }
                if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'))) return false;
            }
            return s[14] == '4' && (s[19] == '8' || s[19] == '9' || s[19] == 'a' || s[19] == 'b');
        }

        private bool Enqueue(string name, List<KeyValuePair<string, object>> props)
        {
            long t = now();
            queue.Add(new TelemetryEvent
            {
                Id = newUuid(), InstallId = installId, SessionId = sessionId, Name = name, OccurredAt = t, Props = props,
            });
            if (dueAt == 0) dueAt = t + SendDelayMs + (long)(random() * SendJitterMs);
            Prune(t);
            Save();
            return true;
        }

        private void Prune(long t)
        {
            int before = queue.Count;
            queue.RemoveAll(e => e.OccurredAt < t - MaxAgeMs);
            if (queue.Count > MaxEvents) queue.RemoveRange(0, queue.Count - MaxEvents);
            while (queue.Count > 0 && Encoding.UTF8.GetByteCount(QueueJson(queue)) > MaxQueueBytes) queue.RemoveAt(0);
            losses += before - queue.Count;
        }

        private void Drop(List<string> ids)
        {
            var gone = new HashSet<string>(ids, StringComparer.Ordinal);
            queue.RemoveAll(e => gone.Contains(e.Id));
        }

        private List<KeyValuePair<string, object>> CleanProps(IDictionary<string, object> props)
        {
            var clean = new List<KeyValuePair<string, object>>();
            if (props == null) return clean;
            foreach (KeyValuePair<string, object> pair in props)
            {
                if (clean.Count >= MaxProps) break;
                if (Array.IndexOf(AllowedProps, pair.Key) < 0) continue;
                bool numericKey = Array.IndexOf(NumericProps, pair.Key) >= 0;
                object v = pair.Value;
                if (v is bool) clean.Add(new KeyValuePair<string, object>(pair.Key, v));
                else if (v is int || v is long || v is short || v is byte || v is uint)
                {
                    long n = Convert.ToInt64(v, CultureInfo.InvariantCulture);
                    if (Math.Abs(n) <= 1000000000000L) clean.Add(new KeyValuePair<string, object>(pair.Key, n));
                }
                else if (v is float || v is double)
                {
                    double d = Convert.ToDouble(v, CultureInfo.InvariantCulture);
                    if (!double.IsNaN(d) && !double.IsInfinity(d) && Math.Abs(d) <= 1e12)
                        clean.Add(new KeyValuePair<string, object>(pair.Key, d));
                }
                else if (v is string && !numericKey && NameOk((string)v)) clean.Add(new KeyValuePair<string, object>(pair.Key, v));
            }
            return clean;
        }

        private static void WriteEvent(StringBuilder sb, TelemetryEvent e)
        {
            sb.Append("{\"id\":");
            TelemetryJson.WriteString(sb, e.Id);
            sb.Append(",\"install_id\":");
            TelemetryJson.WriteString(sb, e.InstallId);
            sb.Append(",\"session_id\":");
            TelemetryJson.WriteString(sb, e.SessionId);
            sb.Append(",\"name\":");
            TelemetryJson.WriteString(sb, e.Name);
            sb.Append(",\"occurred_at\":").Append(e.OccurredAt.ToString(CultureInfo.InvariantCulture));
            sb.Append(",\"props\":{");
            for (int i = 0; i < e.Props.Count; i++)
            {
                if (i > 0) sb.Append(',');
                TelemetryJson.WriteString(sb, e.Props[i].Key);
                sb.Append(':');
                TelemetryJson.WriteValue(sb, e.Props[i].Value);
            }
            sb.Append("}}");
        }

        private static string QueueJson(List<TelemetryEvent> events)
        {
            var sb = new StringBuilder();
            sb.Append('[');
            for (int i = 0; i < events.Count; i++)
            {
                if (i > 0) sb.Append(',');
                WriteEvent(sb, events[i]);
            }
            sb.Append(']');
            return sb.ToString();
        }

        private byte[] ClearBytes(List<TelemetryEvent> events)
        {
            var sb = new StringBuilder();
            sb.Append("{\"app\":");
            TelemetryJson.WriteString(sb, cfg.App);
            sb.Append(",\"environment\":");
            TelemetryJson.WriteString(sb, cfg.Environment);
            sb.Append(",\"platform\":");
            TelemetryJson.WriteString(sb, cfg.Platform);
            if (NameOk(cfg.Version)) { sb.Append(",\"version\":"); TelemetryJson.WriteString(sb, cfg.Version); }
            if (NameOk(cfg.Os)) { sb.Append(",\"os\":"); TelemetryJson.WriteString(sb, cfg.Os); }
            if (NameOk(cfg.Device)) { sb.Append(",\"device\":"); TelemetryJson.WriteString(sb, cfg.Device); }
            if (LocaleOk(cfg.Locale)) { sb.Append(",\"locale\":"); TelemetryJson.WriteString(sb, cfg.Locale); }
            sb.Append(",\"sdk_version\":\"").Append(SdkVersion).Append("\",\"events\":").Append(QueueJson(events)).Append('}');
            return Encoding.UTF8.GetBytes(sb.ToString());
        }

        private void Save()
        {
            if (store == null) return;
            var sb = new StringBuilder();
            sb.Append("{\"schema\":1,\"consent\":").Append(consent ? "true" : "false");
            sb.Append(",\"opted_out\":").Append(!consent && optedOut ? "true" : "false");
            sb.Append(",\"install_id\":");
            TelemetryJson.WriteString(sb, consent ? installId : "");
            sb.Append(",\"queue\":").Append(consent ? QueueJson(queue) : "[]").Append('}');
            store.Save(sb.ToString());
        }

        /// <summary>
        /// Restores the saved state. True when the file records a choice (on with a valid install id, or
        /// an opt-out); false for a first launch or an unreadable file, where the policy decides.
        /// </summary>
        private bool Load()
        {
            string text;
            try { text = store == null ? null : store.Load(); }
            catch (Exception) { return false; }
            var root = TelemetryJson.Parse(text) as Dictionary<string, object>;
            if (root == null) return false;
            object c;
            object id;
            object off;
            if (root.TryGetValue("opted_out", out off) && off is bool && (bool)off)
            {
                optedOut = true;
                return true;
            }
            if (!root.TryGetValue("consent", out c) || !(c is bool) || !(bool)c) return false;
            if (!root.TryGetValue("install_id", out id) || !IsUuid(id as string)) return false;
            consent = true;
            installId = (string)id;
            object raw;
            var list = root.TryGetValue("queue", out raw) ? raw as List<object> : null;
            if (list != null)
                foreach (object item in list)
                {
                    TelemetryEvent e = ReadEvent(item as Dictionary<string, object>);
                    if (e != null) queue.Add(e);
                }
            Prune(now());
            return true;
        }

        private TelemetryEvent ReadEvent(Dictionary<string, object> d)
        {
            if (d == null) return null;
            object id, install, name, at, session, props;
            if (!d.TryGetValue("id", out id) || !IsUuid(id as string)) return null;
            if (!d.TryGetValue("install_id", out install) || !IsUuid(install as string)) return null;
            if (!d.TryGetValue("name", out name) || !NameOk(name as string)) return null;
            if (!d.TryGetValue("occurred_at", out at) || !(at is double)) return null;
            d.TryGetValue("session_id", out session);
            d.TryGetValue("props", out props);
            var raw = new Dictionary<string, object>();
            var map = props as Dictionary<string, object>;
            if (map != null)
                foreach (KeyValuePair<string, object> p in map)
                {
                    object v = p.Value;
                    if (v is double && Math.Abs((double)v) < 9e15 && Math.Floor((double)v) == (double)v) v = (long)(double)v;
                    raw[p.Key] = v;
                }
            return new TelemetryEvent
            {
                Id = (string)id, InstallId = (string)install, SessionId = session as string ?? "", Name = (string)name,
                OccurredAt = (long)(double)at, Props = CleanProps(raw),
            };
        }

        private static string UtcDay(long ms)
        {
            return DateTimeOffset.FromUnixTimeMilliseconds(ms).UtcDateTime.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
        }

        private static int RejectedCount(string body)
        {
            var root = TelemetryJson.Parse(body) as Dictionary<string, object>;
            object rejected;
            if (root != null && root.TryGetValue("rejected", out rejected) && rejected is double)
                return Math.Max(0, (int)(double)rejected);
            return 0;
        }

        private static long RetryAfterMs(string header, int fallbackSeconds)
        {
            double seconds;
            if (!string.IsNullOrEmpty(header) &&
                double.TryParse(header, NumberStyles.Float, CultureInfo.InvariantCulture, out seconds) && seconds > 0)
                return (long)(Math.Min(seconds, 86400.0) * 1000.0);
            return fallbackSeconds * 1000L;
        }

        private static long DefaultNow() { return DateTimeOffset.UtcNow.ToUnixTimeMilliseconds(); }

        private static readonly Random Jitter = new Random();
        private static double DefaultRandom() { lock (Jitter) return Jitter.NextDouble(); }

        private static byte[] DefaultNonce()
        {
            byte[] nonce = new byte[12];
            using (RandomNumberGenerator rng = RandomNumberGenerator.Create()) rng.GetBytes(nonce);
            return nonce;
        }

        private static string DefaultUuid()
        {
            byte[] b = new byte[16];
            using (RandomNumberGenerator rng = RandomNumberGenerator.Create()) rng.GetBytes(b);
            b[6] = (byte)((b[6] & 0x0F) | 0x40);
            b[8] = (byte)((b[8] & 0x3F) | 0x80);
            var sb = new StringBuilder(36);
            for (int i = 0; i < 16; i++)
            {
                if (i == 4 || i == 6 || i == 8 || i == 10) sb.Append('-');
                sb.Append(b[i].ToString("x2", CultureInfo.InvariantCulture));
            }
            return sb.ToString();
        }
    }
}
