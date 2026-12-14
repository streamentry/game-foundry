#if EVERGROVE_TELEMETRY
using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
using Evergrove.Core;
using UnityEngine;
using UnityEngine.Networking;

namespace Evergrove.UnityClient
{
    /// <summary>
    /// Opt-in usage telemetry for the factory service (https://telemetry.runlumi.app). The whole file is
    /// compiled only when a build defines EVERGROVE_TELEMETRY, which Assets/Editor/EvergroveTelemetryBuild.cs
    /// does only when the build environment supplies an endpoint and ingestion key. A default build, and
    /// every store build today, contains no lifecycle hook, no UnityWebRequest call and no config from this
    /// file. (The pure Core/Telemetry*.cs classes are always compiled but nothing in a default build calls them.)
    ///
    /// Even in a telemetry build nothing is stored or sent until SetConsent(true) is called from an explicit
    /// player choice (no such screen exists yet: it needs founder approval, localized copy and an updated
    /// privacy policy, see docs/specs/proposals/measurement-decision-2026-11-24.md). The rules live in the
    /// pure, tested TelemetryClient; this class only supplies storage, HTTP and app lifecycle.
    /// </summary>
    public sealed class MosseloraTelemetry : MonoBehaviour
    {
        private const string ConfigResource = "EvergroveTelemetry";
        private const string StateFileName = "evergrove-telemetry-v1.json";
        private const float PumpSeconds = 1f;
        private const float HeartbeatSeconds = 60f;

        private static MosseloraTelemetry instance;

        private TelemetryClient client;
        private FileStore store;
        private UnityWebRequest activeRequest;
        private bool sending;
        private float lastHeartbeat;

        [Serializable]
        private sealed class BuildConfig
        {
            public string endpoint;
            public string key;
            public string kid;
            public string environment;
        }

        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
        private static void Bootstrap()
        {
            if (instance != null) return;
            TelemetryConfig config = LoadConfig();
            if (config == null) return; // no build-time config: nothing is created and nothing runs
            var host = new GameObject("Mosselora telemetry");
            DontDestroyOnLoad(host);
            instance = host.AddComponent<MosseloraTelemetry>();
            instance.store = new FileStore(Path.Combine(Application.persistentDataPath, StateFileName));
            instance.client = new TelemetryClient(config, instance.store);
            if (!instance.client.Available) { Destroy(host); instance = null; return; }
            if (instance.client.Consent) instance.client.Foreground();
            instance.StartCoroutine(instance.Pump());
        }

        /// <summary>True when the build carries valid telemetry config.</summary>
        public static bool Available { get { return instance != null && instance.client.Available; } }

        public static bool Consent { get { return instance != null && instance.client.Consent; } }

        /// <summary>Call only from an explicit player choice. False wipes the queue, install id and local file.</summary>
        public static void SetConsent(bool on)
        {
            if (instance == null) return;
            if (!on && instance.activeRequest != null) instance.activeRequest.Abort();
            instance.client.SetConsent(on);
            if (on) instance.client.Foreground();
            else instance.store.Delete();
        }

        /// <summary>Coarse allowlisted events only (see TelemetryClient.DefaultEvents), numeric level or step.</summary>
        public static void Track(string eventName, IDictionary<string, object> props = null)
        {
            if (instance != null) instance.client.Track(eventName, props);
        }

        private void OnApplicationPause(bool paused)
        {
            if (client == null) return;
            if (paused) client.Background(); else client.Foreground();
        }

        private void OnApplicationFocus(bool focused)
        {
            if (client == null) return;
            if (focused) client.Foreground(); else client.Background();
        }

        private void OnApplicationQuit()
        {
            if (client != null) client.Background();
        }

        private IEnumerator Pump()
        {
            var wait = new WaitForSecondsRealtime(PumpSeconds);
            while (true)
            {
                yield return wait;
                if (!client.Consent) continue;
                if (Time.unscaledTime - lastHeartbeat >= HeartbeatSeconds)
                {
                    lastHeartbeat = Time.unscaledTime;
                    client.Heartbeat();
                }
                if (sending || client.NextDelayMs() != 0) continue;
                TelemetryBatch batch = client.PrepareBatch();
                if (batch != null) StartCoroutine(Send(batch));
            }
        }

        private IEnumerator Send(TelemetryBatch batch)
        {
            sending = true;
            // Managed AES-GCM over at most 16 KiB takes well under a millisecond, so no worker thread
            // (WebGL has none). The request itself is asynchronous; game logic never waits on it.
            string body = client.Seal(batch);
            if (body == null)
            {
                client.AbortFlight(batch);
                sending = false;
                yield break;
            }
            using (var request = new UnityWebRequest(client.EndpointUrl, UnityWebRequest.kHttpVerbPOST))
            {
                request.uploadHandler = new UploadHandlerRaw(Encoding.UTF8.GetBytes(body));
                request.downloadHandler = new DownloadHandlerBuffer();
                request.SetRequestHeader("Content-Type", "application/json");
                request.timeout = 10;
                activeRequest = request;
                yield return request.SendWebRequest();
                activeRequest = null;
                bool answered = request.result == UnityWebRequest.Result.Success ||
                                request.result == UnityWebRequest.Result.ProtocolError;
                client.FinishFlight(batch, answered ? (int)request.responseCode : 0,
                    request.GetResponseHeader("Retry-After"), answered ? request.downloadHandler.text : "");
            }
            sending = false;
        }

        private static TelemetryConfig LoadConfig()
        {
            TextAsset asset = Resources.Load<TextAsset>(ConfigResource);
            if (asset == null) return null;
            BuildConfig file;
            try { file = JsonUtility.FromJson<BuildConfig>(asset.text); }
            catch (Exception) { return null; }
            if (file == null || string.IsNullOrEmpty(file.endpoint) || string.IsNullOrEmpty(file.key)) return null;
            return new TelemetryConfig
            {
                Endpoint = file.endpoint,
                Key = file.key,
                Kid = string.IsNullOrEmpty(file.kid) ? "v1" : file.kid,
                App = (Application.identifier ?? "").ToLowerInvariant(),
                Environment = Application.isEditor || Debug.isDebugBuild ? "development"
                    : (string.IsNullOrEmpty(file.environment) ? "production" : file.environment),
                Platform = PlatformName(),
                Version = Application.version ?? "",
                Os = OsMajorMinor(SystemInfo.operatingSystem),
                Device = Application.platform == RuntimePlatform.WebGLPlayer ? "web"
                    : (SystemInfo.deviceType == DeviceType.Handheld ? "mobile" : "desktop"),
                Locale = CultureInfo.CurrentCulture.Name,
            };
        }

        private static string PlatformName()
        {
            switch (Application.platform)
            {
                case RuntimePlatform.IPhonePlayer: return "ios";
                case RuntimePlatform.Android: return "android";
                case RuntimePlatform.OSXPlayer:
                case RuntimePlatform.OSXEditor: return "macos";
                case RuntimePlatform.WindowsPlayer:
                case RuntimePlatform.WindowsEditor: return "windows";
                case RuntimePlatform.LinuxPlayer:
                case RuntimePlatform.LinuxEditor: return "linux";
                case RuntimePlatform.WebGLPlayer: return "web";
                default: return "other";
            }
        }

        // "iOS 18.1.2" or "Android OS 14 / API-34 (...)": keep only the first major[.minor], never a device model.
        private static string OsMajorMinor(string text)
        {
            Match m = Regex.Match(text ?? "", @"\d+(\.\d+)?");
            return m.Success ? m.Value : "unknown";
        }

        /// <summary>One small JSON file in the app's private data folder, replaced atomically.</summary>
        private sealed class FileStore : ITelemetryStore
        {
            private readonly string path;
            public FileStore(string filePath) { path = filePath; }

            public string Load()
            {
                try { return File.Exists(path) ? File.ReadAllText(path) : null; }
                catch (Exception) { return null; }
            }

            public void Save(string json)
            {
                try
                {
                    string temp = path + ".tmp";
                    File.WriteAllText(temp, json);
                    if (File.Exists(path)) File.Delete(path);
                    File.Move(temp, path);
                }
                catch (Exception) { /* best effort: telemetry must never break the game */ }
            }

            public void Delete()
            {
                try
                {
                    if (File.Exists(path)) File.Delete(path);
                    if (File.Exists(path + ".tmp")) File.Delete(path + ".tmp");
                }
                catch (Exception) { }
            }
        }
    }
}
#endif
