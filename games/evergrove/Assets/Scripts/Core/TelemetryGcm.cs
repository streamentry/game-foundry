using System;
using System.Security.Cryptography;

namespace Evergrove.Core
{
    /// <summary>
    /// AES-256-GCM (NIST SP 800-38D, 96-bit nonce, 128-bit tag) built from the platform's AES block
    /// cipher in ECB mode: CTR keystream plus GHASH over GF(2^128). It exists because Unity's Mono and
    /// IL2CPP runtimes cannot be assumed to ship System.Security.Cryptography.AesGcm; plain Aes in ECB
    /// mode is available on every Unity player target. Checked against the NIST AES-256 cases, OpenSSL
    /// output and the telemetry wire vector in TelemetryOptInTests. Not constant time beyond the tag
    /// comparison; meant for small telemetry batches only (at most 16 KiB).
    /// </summary>
    public static class TelemetryGcm
    {
        public const int TagBytes = 16;
        private const int Block = 16;

        /// <summary>Returns ciphertext followed by the 16-byte tag, or null for a bad key or nonce size.</summary>
        public static byte[] Seal(byte[] key, byte[] nonce, byte[] aad, byte[] plaintext)
        {
            if (key == null || key.Length != 32 || nonce == null || nonce.Length != 12) return null;
            aad = aad ?? new byte[0];
            plaintext = plaintext ?? new byte[0];
            using (Aes aes = Aes.Create())
            {
                aes.Key = key;
                aes.Mode = CipherMode.ECB;
                aes.Padding = PaddingMode.None;
                using (ICryptoTransform ecb = aes.CreateEncryptor())
                {
                    byte[] h = EncryptBlocks(ecb, new byte[Block]);
                    byte[] mask = EncryptBlocks(ecb, CounterBlock(nonce, 1));
                    byte[] ciphertext = Ctr(ecb, nonce, plaintext);
                    byte[] tag = ComputeTag(h, aad, ciphertext, mask);
                    byte[] sealedBytes = new byte[ciphertext.Length + TagBytes];
                    Buffer.BlockCopy(ciphertext, 0, sealedBytes, 0, ciphertext.Length);
                    Buffer.BlockCopy(tag, 0, sealedBytes, ciphertext.Length, TagBytes);
                    return sealedBytes;
                }
            }
        }

        /// <summary>Verifies the tag, then decrypts. False when anything does not match.</summary>
        public static bool Open(byte[] key, byte[] nonce, byte[] aad, byte[] sealedBytes, out byte[] plaintext)
        {
            plaintext = null;
            if (key == null || key.Length != 32 || nonce == null || nonce.Length != 12 ||
                sealedBytes == null || sealedBytes.Length < TagBytes) return false;
            aad = aad ?? new byte[0];
            using (Aes aes = Aes.Create())
            {
                aes.Key = key;
                aes.Mode = CipherMode.ECB;
                aes.Padding = PaddingMode.None;
                using (ICryptoTransform ecb = aes.CreateEncryptor())
                {
                    byte[] h = EncryptBlocks(ecb, new byte[Block]);
                    byte[] mask = EncryptBlocks(ecb, CounterBlock(nonce, 1));
                    int length = sealedBytes.Length - TagBytes;
                    byte[] ciphertext = new byte[length];
                    Buffer.BlockCopy(sealedBytes, 0, ciphertext, 0, length);
                    byte[] expected = ComputeTag(h, aad, ciphertext, mask);
                    int diff = 0;
                    for (int i = 0; i < TagBytes; i++) diff |= expected[i] ^ sealedBytes[length + i];
                    if (diff != 0) return false;
                    plaintext = Ctr(ecb, nonce, ciphertext);
                    return true;
                }
            }
        }

        private static byte[] CounterBlock(byte[] nonce, uint counter)
        {
            byte[] block = new byte[Block];
            Buffer.BlockCopy(nonce, 0, block, 0, 12);
            block[12] = (byte)(counter >> 24);
            block[13] = (byte)(counter >> 16);
            block[14] = (byte)(counter >> 8);
            block[15] = (byte)counter;
            return block;
        }

        private static byte[] EncryptBlocks(ICryptoTransform ecb, byte[] input)
        {
            byte[] output = new byte[input.Length];
            int done = 0;
            while (done < input.Length)
            {
                // One call per run of blocks; loop in case a runtime only processes part of the input.
                int written = ecb.TransformBlock(input, done, input.Length - done, output, done);
                if (written <= 0) throw new CryptographicException("AES ECB produced no output");
                done += written;
            }
            return output;
        }

        // CTR with counter blocks nonce || uint32(2), uint32(3), ... (counter 1 is reserved for the tag).
        private static byte[] Ctr(ICryptoTransform ecb, byte[] nonce, byte[] data)
        {
            if (data.Length == 0) return new byte[0];
            int blocks = (data.Length + Block - 1) / Block;
            byte[] counters = new byte[blocks * Block];
            for (int b = 0; b < blocks; b++)
                Buffer.BlockCopy(CounterBlock(nonce, (uint)(b + 2)), 0, counters, b * Block, Block);
            byte[] stream = EncryptBlocks(ecb, counters);
            byte[] output = new byte[data.Length];
            for (int i = 0; i < data.Length; i++) output[i] = (byte)(data[i] ^ stream[i]);
            return output;
        }

        private static byte[] ComputeTag(byte[] h, byte[] aad, byte[] ciphertext, byte[] mask)
        {
            ulong hh = ReadBigEndian(h, 0);
            ulong hl = ReadBigEndian(h, 8);
            ulong yh = 0, yl = 0;
            Absorb(ref yh, ref yl, hh, hl, aad);
            Absorb(ref yh, ref yl, hh, hl, ciphertext);
            yh ^= (ulong)aad.Length * 8UL;
            yl ^= (ulong)ciphertext.Length * 8UL;
            Multiply(ref yh, ref yl, hh, hl);
            byte[] tag = new byte[Block];
            WriteBigEndian(tag, 0, yh);
            WriteBigEndian(tag, 8, yl);
            for (int i = 0; i < Block; i++) tag[i] ^= mask[i];
            return tag;
        }

        private static void Absorb(ref ulong yh, ref ulong yl, ulong hh, ulong hl, byte[] data)
        {
            byte[] block = new byte[Block];
            for (int offset = 0; offset < data.Length; offset += Block)
            {
                Array.Clear(block, 0, Block);
                Buffer.BlockCopy(data, offset, block, 0, Math.Min(Block, data.Length - offset));
                yh ^= ReadBigEndian(block, 0);
                yl ^= ReadBigEndian(block, 8);
                Multiply(ref yh, ref yl, hh, hl);
            }
        }

        // x = x * h in GF(2^128). Bit 0 of the GCM bit string is the top bit of the first byte.
        private static void Multiply(ref ulong xh, ref ulong xl, ulong hh, ulong hl)
        {
            ulong zh = 0, zl = 0, vh = hh, vl = hl;
            for (int i = 0; i < 128; i++)
            {
                ulong bit = i < 64 ? (xh >> (63 - i)) & 1UL : (xl >> (127 - i)) & 1UL;
                if (bit == 1UL) { zh ^= vh; zl ^= vl; }
                ulong lsb = vl & 1UL;
                vl = (vl >> 1) | (vh << 63);
                vh >>= 1;
                if (lsb == 1UL) vh ^= 0xE100000000000000UL;
            }
            xh = zh;
            xl = zl;
        }

        private static ulong ReadBigEndian(byte[] bytes, int at)
        {
            ulong v = 0;
            for (int i = 0; i < 8; i++) v = (v << 8) | bytes[at + i];
            return v;
        }

        private static void WriteBigEndian(byte[] bytes, int at, ulong value)
        {
            for (int i = 0; i < 8; i++) bytes[at + i] = (byte)(value >> (56 - 8 * i));
        }
    }
}
