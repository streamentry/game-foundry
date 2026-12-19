using System;
using System.IO;
using UnityEditor;
using UnityEngine;

namespace Evergrove.UnityClient.Editor
{
    /// <summary>
    /// Build-time injection of the factory telemetry config (default-on usage statistics, owner decision
    /// 2026-12-19). The telemetry code is in every build; this file decides whether a build can send.
    ///
    /// Reads TELEMETRY_ENDPOINT, TELEMETRY_KEY and TELEMETRY_KID (the older EVERGROVE_TELEMETRY_* names are
    /// used when the new ones are unset; the same variables as tools/telemetry_config.py for the Godot games):
    ///   TELEMETRY_ENDPOINT  https base URL, e.g. https://telemetry.runlumi.app (a trailing /v1/ingest is trimmed)
    ///   TELEMETRY_KEY       the shared client ingestion key: 32 random bytes, base64url, no padding (43 chars).
    ///                       Never the operator/admin token.
    ///   TELEMETRY_KID       key id, 1-32 of A-Z a-z 0-9 _ -; default v1
    /// With neither endpoint nor key set it does nothing: no config, so the build sends nothing and shows
    /// no switch. Otherwise Stage writes Assets/Resources/EvergroveTelemetry.json (git-ignored) with the app
    /// id (the stable store id, lowercase) and the environment (production for release candidates,
    /// development otherwise); Restore, called in the build's finally, deletes it again. The key is never
    /// logged. Not executed here: needs a licensed Unity Editor.
    /// </summary>
    public static class EvergroveTelemetryBuild
    {
        private const string ConfigPath = "Assets/Resources/EvergroveTelemetry.json";
        private const string IngestPath = "/v1/ingest";
        private static bool staged;

        /// <summary>Writes the config for this build when the environment supplies it. True when staged.</summary>
        public static bool Stage(bool releaseCandidate, string appId)
        {
            string endpoint = Read("ENDPOINT").TrimEnd('/');
            if (endpoint.EndsWith(IngestPath, StringComparison.Ordinal))
                endpoint = endpoint.Substring(0, endpoint.Length - IngestPath.Length);
            string key = Read("KEY");
            string kid = Read("KID");
            if (kid.Length == 0) kid = "v1";
            if (endpoint.Length == 0 && key.Length == 0) return false;
            if (!endpoint.StartsWith("https://", StringComparison.Ordinal) || endpoint.Length < 12)
                throw new InvalidOperationException("TELEMETRY_ENDPOINT must be an https:// base URL and TELEMETRY_KEY must be set with it.");
            if (!KeyOk(key))
                throw new InvalidOperationException("TELEMETRY_KEY must be base64url (no padding) decoding to exactly 32 bytes.");
            if (!KidOk(kid))
                throw new InvalidOperationException("TELEMETRY_KID must be 1-32 characters of A-Z a-z 0-9 _ -.");
            string app = (appId ?? "").ToLowerInvariant();
            foreach (string value in new[] { endpoint, app })
                if (value.IndexOfAny(new[] { '"', '\\', '\n', '\r', ' ' }) >= 0)
                    throw new InvalidOperationException("Telemetry endpoint and app id must not contain quotes, backslashes, spaces or line breaks.");
            string environment = releaseCandidate ? "production" : "development";
            string json = "{\"endpoint\":\"" + endpoint + "\",\"key\":\"" + key + "\",\"kid\":\"" + kid +
                          "\",\"app\":\"" + app + "\",\"environment\":\"" + environment + "\",\"policy\":\"default_on\"}";
            staged = true; // set first, so Restore removes even a partly written file
            File.WriteAllText(ConfigPath, json);
            AssetDatabase.ImportAsset(ConfigPath);
            Debug.Log("Telemetry config staged for this build (app " + app + ", environment " + environment +
                      ", endpoint " + endpoint + ", key not shown).");
            return true;
        }

        /// <summary>Removes the staged config and its meta file. Safe to call when nothing was staged.</summary>
        public static void Restore()
        {
            if (!staged) return; // never touch a file this build did not write
            staged = false;
            if (File.Exists(ConfigPath)) File.Delete(ConfigPath);
            if (File.Exists(ConfigPath + ".meta")) File.Delete(ConfigPath + ".meta");
            AssetDatabase.Refresh();
        }

        private static bool KeyOk(string key)
        {
            if (key.Length != 43) return false; // 32 bytes as unpadded base64url
            foreach (char c in key)
                if (!((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-' || c == '_'))
                    return false;
            return "AEIMQUYcgkosw048".IndexOf(key[42]) >= 0; // the last char carries only 4 bits of key data
        }

        private static bool KidOk(string kid)
        {
            if (kid.Length < 1 || kid.Length > 32) return false;
            foreach (char c in kid)
                if (!((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-' || c == '_'))
                    return false;
            return true;
        }

        // TELEMETRY_<name>, else the older EVERGROVE_TELEMETRY_<name>.
        private static string Read(string name)
        {
            string value = Environment.GetEnvironmentVariable("TELEMETRY_" + name);
            if (string.IsNullOrWhiteSpace(value)) value = Environment.GetEnvironmentVariable("EVERGROVE_TELEMETRY_" + name);
            return string.IsNullOrWhiteSpace(value) ? "" : value.Trim();
        }
    }
}
