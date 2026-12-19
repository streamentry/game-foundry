using System;
using System.Text;

namespace Evergrove.Core
{
    /// <summary>
    /// Wire format of the factory telemetry service (telemetry repo, docs/FACTORY.md "Wire format"):
    /// base64url, the AAD string and the encrypted JSON envelope. Pure and static.
    /// </summary>
    public static class TelemetryEnvelope
    {
        public const int MaxClearBytes = 16384;

        public static string Base64Url(byte[] bytes)
        {
            return Convert.ToBase64String(bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_');
        }

        /// <summary>Decodes unpadded base64url; null when the text is not valid.</summary>
        public static byte[] FromBase64Url(string text)
        {
            if (string.IsNullOrEmpty(text) || text.Length % 4 == 1) return null;
            foreach (char c in text) if (!IsUrlSafe(c)) return null;
            string padded = text.Replace('-', '+').Replace('_', '/');
            padded = padded.PadRight((padded.Length + 3) / 4 * 4, '=');
            try { return Convert.FromBase64String(padded); }
            catch (FormatException) { return null; }
        }

        public static byte[] Aad(string kid)
        {
            return Encoding.UTF8.GetBytes("telemetry:v1:" + kid + ":POST:/v1/ingest");
        }

        /// <summary>True when the key id and key could produce a valid envelope (32 raw key bytes).</summary>
        public static bool ValidCredentials(string key, string kid)
        {
            if (string.IsNullOrEmpty(kid) || kid.Length > 32) return false;
            foreach (char c in kid) if (!IsUrlSafe(c)) return false;
            byte[] raw = FromBase64Url(key);
            return raw != null && raw.Length == 32;
        }

        /// <summary>Outer JSON body, or null when anything is invalid. The nonce must be 12 fresh random bytes.</summary>
        public static string Build(byte[] clear, string key, string kid, byte[] nonce)
        {
            if (clear == null || clear.Length > MaxClearBytes || !ValidCredentials(key, kid)) return null;
            byte[] sealedBytes = TelemetryGcm.Seal(FromBase64Url(key), nonce, Aad(kid), clear);
            if (sealedBytes == null) return null;
            return "{\"v\":1,\"kid\":\"" + kid + "\",\"nonce\":\"" + Base64Url(nonce) +
                   "\",\"ciphertext\":\"" + Base64Url(sealedBytes) + "\"}";
        }

        private static bool IsUrlSafe(char c)
        {
            return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-' || c == '_';
        }
    }
}
