using System;
using System.IO;
using UnityEditor;
using UnityEngine;

namespace Evergrove.UnityClient.Editor
{
    /// <summary>
    /// Opt-in build-time injection of the factory telemetry config. Nothing happens unless the build
    /// environment sets EVERGROVE_TELEMETRY_ENDPOINT and EVERGROVE_TELEMETRY_KEY (the shared ingestion key,
    /// never the operator token; EVERGROVE_TELEMETRY_KID defaults to v1, EVERGROVE_TELEMETRY_ENVIRONMENT to
    /// production). Then Stage writes Assets/Resources/EvergroveTelemetry.json (git-ignored) and returns the
    /// EVERGROVE_TELEMETRY scripting define for this build only; Restore deletes the file again. The key is
    /// never logged. Not executed here: needs a licensed Unity Editor.
    /// </summary>
    public static class EvergroveTelemetryBuild
    {
        public const string Define = "EVERGROVE_TELEMETRY";
        private const string ConfigPath = "Assets/Resources/EvergroveTelemetry.json";
        private static bool staged;

        /// <summary>Returns the extra scripting defines for this build (empty when telemetry is not requested).</summary>
        public static string[] Stage()
        {
            string endpoint = Read("EVERGROVE_TELEMETRY_ENDPOINT");
            string key = Read("EVERGROVE_TELEMETRY_KEY");
            if (endpoint.Length == 0 && key.Length == 0) return new string[0];
            if (!endpoint.StartsWith("https://", StringComparison.Ordinal) || key.Length == 0)
                throw new InvalidOperationException("EVERGROVE_TELEMETRY_ENDPOINT must be https:// and EVERGROVE_TELEMETRY_KEY must be set together.");
            foreach (string value in new[] { endpoint, key, Read("EVERGROVE_TELEMETRY_KID"), Read("EVERGROVE_TELEMETRY_ENVIRONMENT") })
                if (value.IndexOfAny(new[] { '"', '\\', '\n', '\r' }) >= 0)
                    throw new InvalidOperationException("Telemetry config values must not contain quotes, backslashes or line breaks.");
            string kid = Read("EVERGROVE_TELEMETRY_KID");
            string environment = Read("EVERGROVE_TELEMETRY_ENVIRONMENT");
            string json = "{\"endpoint\":\"" + endpoint + "\",\"key\":\"" + key + "\",\"kid\":\"" + (kid.Length == 0 ? "v1" : kid) +
                          "\",\"environment\":\"" + (environment.Length == 0 ? "production" : environment) + "\"}";
            File.WriteAllText(ConfigPath, json);
            staged = true;
            AssetDatabase.ImportAsset(ConfigPath);
            Debug.Log("EVERGROVE_TELEMETRY build: config staged (endpoint " + endpoint + ", key not shown).");
            return new[] { Define };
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

        private static string Read(string name)
        {
            string value = Environment.GetEnvironmentVariable(name);
            return string.IsNullOrWhiteSpace(value) ? "" : value.Trim();
        }
    }
}
