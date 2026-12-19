using System;
using System.Collections.Generic;
using System.IO;
using System.Text;
using Evergrove.Core;

/// <summary>
/// Usage telemetry for the factory service, ON by default (owner decision 2026-12-19) and compiled into every
/// build: the build-time config decides. Covers the managed AES-GCM (NIST, OpenSSL and the cross-SDK wire
/// vector); the default-on first launch, the Settings switch's opt-out (kept across launches) and opt-in
/// again with a new install id; darkness without config; the opt_in policy; allowlist, queue, retry and
/// wipe rules; and source audits (no define needed, first-party endpoint only, switch in Settings, build
/// step). Was TelemetryOptInTests (opt-in, compiled out) before 2026-12-19. Does not prove Unity Mono/IL2CPP,
/// a device, or the live endpoint.
/// </summary>
internal static class TelemetryDefaultOnTests
{
    private const string Key = "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8"; // test-only key from the SDK wire vector
    private const long Start = 1797163200000L; // 2026-12-13T12:00:00Z
    private const long Day = 86400000L;

    private static int assertions;
    private static long clock;
    private static int counter;

    private sealed class MemoryStore : ITelemetryStore
    {
        public string Text;
        public int Saves;
        public string Load() { return Text; }
        public void Save(string json) { Saves++; Text = json; }
    }

    private static readonly string[][] OpenSslCases =
    {
            new[] { "0c192633404d5a6774818e9ba8b5c2cfdce9f603101d2a3744515e6b7885929f", "0e2b4865829fbcd9f613304d", "",
                "",
                "2bf017078781b421bf188f887262a097" },
            new[] { "13202d3a4754616e7b8895a2afbcc9d6e3f0fd0a1724313e4b5865727f8c99a6", "193653708daac7e4011e3b58", "",
                "06",
                "697d47d14422d901ea824e907ed765b5ba" },
            new[] { "1a2734414e5b6875828f9ca9b6c3d0ddeaf704111e2b3845525f6c798693a0ad", "24415e7b98b5d2ef0c294663", "102132",
                "09294b6f95bde7134171a3d70d457f",
                "06ebb82595f0513ec3298d3a0e872416c1d843187b0b95d999ed5f996ef6f9" },
            new[] { "212e3b4855626f7c8996a3b0bdcad7e4f1fe0b1825323f4c596673808d9aa7b4", "2f4c6986a3c0ddfa1734516e", "15263748596a7b8c9daebfd0e1f20314",
                "0c2c4e7298c0ea164474a6da104882be",
                "4440f728f60d81432b7c2dea28eca35f81ce58764086c26165708126178dc67d" },
            new[] { "2835424f5c697683909daab7c4d1deebf805121f2c394653606d7a8794a1aebb", "3a577491aecbe805223f5c79", "1a2b3c4d5e6f8091a2b3c4d5e6f708192a3b4c5d6e7f90a1b2c3d4e5f60718",
                "0f2f51759bc3ed194777a9dd134b85c1ff",
                "f44e18fe306cf40a5600ac43a42ed4a49e854db3289f73ea393143ad2591461786" },
            new[] { "2f3c495663707d8a97a4b1becbd8e5f2ff0c192633404d5a6774818e9ba8b5c2", "45627f9cb9d6f3102d4a6784", "",
                "123254789ec6f01c4a7aace0164e88c4024284c80e56a0ec3a8adc3086de3894f2",
                "b6cd224d131ac9257b50e28be1240fa948192e20958af1929ff46900be9c2ec3b4142523753db9b0326be24a97d5569b8d" },
            new[] { "3643505d6a7784919eabb8c5d2dfecf90613202d3a4754616e7b8895a2afbcc9", "506d8aa7c4e1fe1b3855728f", "2435465768798a9bacbdcedff00112233445566778899aabbccddeef001122334455667788",
                "1535577ba1c9f31f4d7dafe319518bc7054587cb1159a3ef3d8ddf3389e13b97f555b71b81e953bf2d9d0f83f971eb67e565e76bf179038f1dad3fd369019b37d57517bb6109b35f0dbd6f23d9914b07c585470bd199632ffdcd9f734921fbd7b595775b",
                "602f15b8d7fe1d9248a70899dc1df3f633a16a82574edf874dc8fdceda71bb10065ea512ee8c0c458476a483b563ff85295c9677e08cb1b97541096062621a562f87c88cc25610aba8c0043b6cd23ad514fb32d768437be6a71b5fff919b60fe303ea76548dc06a6455eb28276b41d186d9701b5" },
            new[] { "3d4a5764717e8b98a5b2bfccd9e6f3000d1a2734414e5b6875828f9ca9b6c3d0", "5b7895b2cfec092643607d9a", "293a4b5c6d7e8fa0b1c2d3e4f5061728394a5b6c7d8e9fb0c1d2e3f405162738495a6b7c8d9eafc0d1e2f30415263748596a7b8c9daebfd0e1f2031425364758",
                "18385a7ea4ccf6225080b2e61c548eca08488ace145ca6f24090e2368ce43e9af858ba1e84ec56c230a01286fc74ee6ae868ea6ef47c069220b042d66c049e3ad8781abe640cb66210c07226dc944e0ac8884a0ed49c663200d0a2764c24fedab8987a5e442c1602f0e0d2c6bcb4aeaaa8a8aaaeb4bcc6d2e0f002162c445e7a98b8dafe244c76a2d00032669cd40e4a88c80a4e94dc2672c01062b60c64be1a78d83a9e046cd642b02092067cf46eea68e86aee74fc8612a030c256ec841eba58f89a3ee48c36e29040f2a65c14ce8a4808ca8e541ce6b2805022f6cca47e5a3818fadec4ac9682706052463c342e2a28282a2e343c465260708296acc4de",
                "c0c12109206736a51de6f953421fe40ca2304ca52fd20fa36c46d1235cf9253ac1c9325561c5f6672dba205d35e04c69541e776786ce4b628362cc9516f6db632650464c1a2aee734bdc90be6c03302f3c0b2590d914c073099b4c000725c71bb57f105620d4416be19dac023f2ccd8f6449d0d49403b25e1f71b7d235aacc7fba891a20ddbbf834e04296807319ae7963579f89011e6e3bd6cf7347457bf9ec61feb797450993f407120ece8992c39a92da33dc3cd2c9cd356b4f4057f84a19e1650d4cbbe6ff265d282e913e52bd5a1a176e1ac723aa954c36622509763f156a74b9167820a7a41ce20c490c2722cc11f16778c9cb67cbbe9cefde6946ae7ddac58dd1f189547cbb78fbcaf1012f" },
            new[] { "44515e6b7885929facb9c6d3e0edfa0714212e3b4855626f7c8996a3b0bdcad7", "6683a0bddaf714314e6b88a5", "2e3f506172",
                "1b3b5d81a7cff9255383b5e91f5791cd0b4b8dd1175fa9f54393e5398fe7419dfb5bbd2187ef59c533a31589ff77f16deb6bed71f77f099523b345d96f07a13ddb7b1dc1670fb96513c37529df97510dcb8b4d11d79f693503d3a5794f2701ddbb9b7d61472f1905f3e3d5c9bfb7b1adababadb1b7bfc9d5e3f305192f47617d9bbbdd01274f79a5d30335699fd7114d8bcb0d5197df2975c31365b90f67c11d7bdb3da1076fd945b32395097ff771ed6beb6df177ff8915a333c559ef8721bd5bfb9d41e78f39e59343f5a95f17d18d4b0bcd91571fe9b5835325f9cfa7815d3b1bfde1c7af9985736355493f37312d2b2b2d31373f495563738599afc7e1fd1b3b5d81a7cff9255383b5e91f5791cd0b4b8dd1175fa9f54393e5398fe7419dfb5bbd2187ef59c533a31589ff77f16deb6bed71f77f099523b345d96f07a13ddb7b1dc1670fb96513c37529df97510dcb8b4d11d79f693503d3a5794f2701ddbb9b7d61472f1905f3e3d5c9bfb7b1adababadb1b7bfc9d5e3f305192f47617d9bbbdd01274f79a5d30335699fd7114d8bcb0d5197df2975c31365b90f67c11d7bdb3da1076fd945b32395097ff771ed6beb6df177ff8915a333c559ef8721bd5bfb9d41e78f39e59343f5a95f17d18d4b0bcd91571fe9b5835325f9cfa7815d3b1bfde1c7af9985736355493f37312d2b2b2d31373f495563738599afc7e1fd1b3b5d81a7cff9255383b5e91f5791cd0b4b8dd1175fa9f54393e5398fe7419dfb5bbd2187ef59c533a31589ff77f16deb6bed71f77f099523b345d96f07a13ddb7b1dc1670fb96513c37529df97510dcb8b4d11d79f693503d3a5794f2701ddbb9b7d61472f1905f3e3d5c9bfb7b1adababadb1b7bfc9d5e3f305192f47617d9bbbdd01274f79a5d30335699fd7114d8bcb0d5197df2975c31365b90f67c11d7bdb3da1076fd945b32395097ff771ed6beb6df177ff8915a333c559ef8721bd5bfb9d41e78f39e59343f5a95f17d18d4b0bcd91571fe9b5835325f9cfa7815d3b1bfde1c7af9985736355493f37312d2b2b2d31373f495563738599afc7e1fd1b3b5d81a7cff9255383b5e91f5791cd0b4b8dd1175fa9f54393e5398fe7419dfb5bbd2187ef59c533a31589ff77f16deb6bed71f77f099523b345d96f07a13ddb7b1dc1670fb96513c37529df97510dcb8b4d11d79f693503d3a5794f2701ddbb9b7d61472f1905f3e3d5c9bfb7b1adababadb1b7bfc9d5e3f305192f47617d9bbbdd01274f79a5d30335699fd7114d8bcb0d5197df2975c31365b90f67c11d7bdb3da1076fd945b32395097ff771ed6beb6df177ff8915a333c559ef8721bd5bfb9d41e78f39e59343f5a95f17d18d4b0bcd91571fe9b5835325f9cfa7815d3b1bfde1c7af9985",
                "e1f55410606353b017936f21ecf1d265329c9d9557a5cc8c044b2de53e0f99e7f55d89cc3dfa77db4886e02ff1f9f4d7074bc0e9ea3100de20329d420202f284be56ca4d23039a513cd1ddd9a096a05681d7f059a68c006b45c4c7f3e98f4e25036b0d38f11511c119bb082fc5649fee03370bedb651a9f230ebda3478dea3c8850295ab3e9d1f59b34220236297aae15f751bf3a7fb8009f56f1048c2460c82f1d3fa7e17433bbf37f1ae74084a47b390c22fe76cf53e548cc9ea459d22b4abf5f39f9afaaf212c8a4917aac31919a7776abfbb7ab040e4d742c2604c22871a7e8fde591ced226126146703e295dbd480ee9cd33067f339f4e04334ccfc3bf5ff61f09dd069dd9e590f3d56705cbec097b3b4c0455a06abd43af2659cf225c09b0ba516304b4b5399b6c302d488d97afc3341e9d5df07cb97f2f9b4c57e8fb53df7e1318587bee941688d74f9384447240063b91cc3596ba6e97d2c5252c3487cda2c2060e7e0303df2dc73562afbfc00a3813d28bae8fe420a0a108012b657ec71b2dc3a4ca22c457ef81581ea104abb3a2da045c477ccc4811d26539d7a12e7278111a3fa63ccc2bde9939c558458a227b7f2978db2e273dcf550a58795e02dc33b48e85ae6afd8232a395063875919f72f635d234759ecbfec8c989f7ae0717702afbfde49e349a091565a8b82ab5f7be87d10ed866092986a2819fa9c2a86bccf1a83fc2f167c4208b186fe4532982c783d623036396618428bee04450bb74c33e6d5405dca12c272ffa80155e9cdfebae20a1fa1a55e8c7e400ebf6167fa675bfa54faef176874fb3b0fb9185de7135b0f8c882d26221b35ca6f875927c9effbd3b33146ac33226d4276573510a422cd44e0db1d72fd0bf3bd652b2965e1dde8a0d1760fcde74a4ba17f6da4c701c138c1b2f727a8183126d8e30b2c9155f2220206b23d5c3e351a375140a72401e438921d79f1d72839cea4553d62991de0979867dfa7ee13db243b6124fd7a77354f5d64dfeb48bfc28f77e858633cac361d8cfb86dada8d925ad9d254ee788fd6c6fc03e57ce904cfe8a0d11668734c6fe0eec2dcd883fab0ba825f468bd7779212baf694046c384050920061f196cce7b3c5a6c50254c632da4f283299eb05c3fe7060bf867ad96e07dbbbc2ac5fdccc6bd71f633975823ac398ef57da44da38583d2bda98a1be3598700741096a6a7ae3ff54f9616cc4ab902de92ed6223d7532883caa954e9308c8de5b8ccce31362d7cb9c089c3597d4204bb6717fe17c7f4f2230d0e30d7681a8a70f1f41997f7b8169af3a552b7303d09cd30ebdfda4b08f75524e3e2771433eddd1ad0d760cd3f7f47fc77047920e6658e4255f5ab9741db8b0f3d0bea61032b62eec6a9ca9e124d63cb03ab7c27426702ce6c975ce81191637002640" }
    };

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("Telemetry test failed: " + message);
    }

    public static int Run()
    {
        ManagedGcm();
        UnconfiguredIsSilent();
        DefaultOnFirstLaunch();
        OptOutStaysOffAcrossLaunches();
        OptInPolicyStaysOff();
        LifecycleEvents();
        Allowlists();
        EnvelopeAndServerRules();
        RetryKeepsIdsAndBacksOff();
        RetryAfterAndPermanentErrors();
        QueueBounds();
        PruneAfterSevenDays();
        OptOutClearsEverything();
        UtcRollover();
        Persistence();
        BatchLimits();
        DefaultHooksAreRandomV4();
        SourceAudits();
        Console.WriteLine("Telemetry default-on tests passed.");
        return assertions;
    }

    // ---- helpers ---------------------------------------------------------------------------------

    private static byte[] Hex(string h)
    {
        byte[] b = new byte[h.Length / 2];
        for (int i = 0; i < b.Length; i++) b[i] = Convert.ToByte(h.Substring(2 * i, 2), 16);
        return b;
    }

    private static string ToHex(byte[] b)
    {
        var sb = new StringBuilder();
        foreach (byte x in b) sb.Append(x.ToString("x2"));
        return sb.ToString();
    }

    private static TelemetryConfig OptInConfig()
    {
        return Config(c => c.Policy = TelemetryClient.OptIn);
    }

    private static TelemetryConfig Config(Action<TelemetryConfig> tweak = null)
    {
        var c = new TelemetryConfig
        {
            Endpoint = "https://telemetry.example.test", Key = Key, Kid = "v1", App = "com.example.testgame",
            Environment = "production", Platform = "android", Version = "1.2.3", Os = "14", Device = "mobile", Locale = "en-US",
        };
        if (tweak != null) tweak(c);
        return c;
    }

    private static TelemetryClient Make(TelemetryConfig config, ITelemetryStore store, long start = Start)
    {
        clock = start;
        return new TelemetryClient(config, store, () => clock,
            () => { counter++; return string.Format("{0:x8}-0000-4000-8000-{1:x12}", counter, counter); },
            () => 0.5,
            () => { byte[] n = new byte[12]; for (int i = 0; i < 12; i++) n[i] = (byte)(counter % 251); return n; });
    }

    private static List<string> Names(string json)
    {
        var names = new List<string>();
        var root = (Dictionary<string, object>)TelemetryJson.Parse(json);
        foreach (object e in (List<object>)root["queue"]) names.Add((string)((Dictionary<string, object>)e)["name"]);
        return names;
    }

    // What the service (src/factory.ts) would do with a body: decrypt with the shared key and AAD.
    private static Dictionary<string, object> ServerOpen(string body)
    {
        var outer = (Dictionary<string, object>)TelemetryJson.Parse(body);
        Expect((double)outer["v"] == 1.0 && (string)outer["kid"] == "v1", "outer envelope has v=1 and kid");
        byte[] plain;
        bool ok = TelemetryGcm.Open(TelemetryEnvelope.FromBase64Url(Key), TelemetryEnvelope.FromBase64Url((string)outer["nonce"]),
            TelemetryEnvelope.Aad("v1"), TelemetryEnvelope.FromBase64Url((string)outer["ciphertext"]), out plain);
        Expect(ok, "server decrypts the envelope with the shared key and AAD");
        Expect(plain.Length <= 16384, "cleartext within 16 KiB");
        Expect(Encoding.UTF8.GetByteCount(body) <= 32768, "outer JSON within 32 KiB");
        return (Dictionary<string, object>)TelemetryJson.Parse(Encoding.UTF8.GetString(plain));
    }

    private static List<string> EventNames(Dictionary<string, object> inner)
    {
        var names = new List<string>();
        foreach (object e in (List<object>)inner["events"]) names.Add((string)((Dictionary<string, object>)e)["name"]);
        return names;
    }

    // ---- managed AES-GCM -------------------------------------------------------------------------

    private static void ManagedGcm()
    {
        // NIST SP 800-38D test case 14 (zero key, one zero block) and 16 (AAD, partial final block).
        byte[] sealedBytes = TelemetryGcm.Seal(new byte[32], new byte[12], new byte[0], new byte[16]);
        Expect(ToHex(sealedBytes) == "cea7403d4d606b6e074ec5d3baf39d18" + "d0d1c8a799996bf0265b98b5d48ab919", "NIST case 14");
        byte[] key = Hex("feffe9928665731c6d6a8f9467308308feffe9928665731c6d6a8f9467308308");
        byte[] iv = Hex("cafebabefacedbaddecaf888");
        byte[] plain = Hex("d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39");
        byte[] aad = Hex("feedfacedeadbeeffeedfacedeadbeefabaddad2");
        sealedBytes = TelemetryGcm.Seal(key, iv, aad, plain);
        Expect(ToHex(sealedBytes) == "522dc1f099567d07f47f37a32a84427d643a8cdcbfe5c0c97598a2bd2555d1aa8cb08e48590dbb3da7b08b1056828838c5f61e6393ba7a0abcc9f662" +
                                     "76fc6ece0f4e1768cddf8853bb2d551b", "NIST case 16");
        byte[] opened;
        Expect(TelemetryGcm.Open(key, iv, aad, sealedBytes, out opened) && ToHex(opened) == ToHex(plain), "NIST case 16 opens");

        // OpenSSL (Node crypto) vectors of many lengths: empty, 1, 15, 16, 17, 33, 100, 255 and 1000 bytes.
        foreach (string[] c in OpenSslCases)
        {
            byte[] s = TelemetryGcm.Seal(Hex(c[0]), Hex(c[1]), Hex(c[2]), Hex(c[3]));
            Expect(ToHex(s) == c[4], "OpenSSL vector, plaintext length " + c[3].Length / 2);
            Expect(TelemetryGcm.Open(Hex(c[0]), Hex(c[1]), Hex(c[2]), Hex(c[4]), out opened) && ToHex(opened) == c[3], "OpenSSL vector opens");
        }

        // The cross-SDK wire vector (sdk/protocol/vector.json): same bytes as the Swift, Kotlin, C# and TS clients.
        string clear = "{\"app\":\"com.runlumi.vector\",\"environment\":\"production\",\"platform\":\"ios\",\"events\":[]}";
        byte[] wire = TelemetryGcm.Seal(TelemetryEnvelope.FromBase64Url(Key), TelemetryEnvelope.FromBase64Url("ICEiIyQlJicoKSor"),
            Encoding.UTF8.GetBytes("telemetry:v1:vector:POST:/v1/ingest"), Encoding.UTF8.GetBytes(clear));
        Expect(TelemetryEnvelope.Base64Url(wire) == "qRjHABy6ICx5Ey_gs22alaUkhbLx5QCaA4ROPmvvMH8c_Ipq40BbrjbHTOIqZnu9gV6F4fQeAUO-Dh5pKt14sPoc72L55Me6qQ-fQtUpSkPvzG55KhYQEUQl77Zk7-_RDnqI-A",
            "wire vector matches the other SDKs");
        // Where the runtime has it, the managed GCM must agree with the platform's own AesGcm.
        byte[] reference = new byte[1234];
        for (int i = 0; i < reference.Length; i++) reference[i] = (byte)(i * 7 + 3);
        byte[] nonce = new byte[12];
        for (int i = 0; i < 12; i++) nonce[i] = (byte)(i + 9);
        byte[] mine = TelemetryGcm.Seal(Hex("00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff"), nonce, aad, reference);
        byte[] platformCipher = new byte[reference.Length];
        byte[] platformTag = new byte[16];
        using (var gcm = new System.Security.Cryptography.AesGcm(Hex("00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff"), 16))
            gcm.Encrypt(nonce, reference, platformCipher, platformTag, aad);
        byte[] combined = new byte[platformCipher.Length + 16];
        Buffer.BlockCopy(platformCipher, 0, combined, 0, platformCipher.Length);
        Buffer.BlockCopy(platformTag, 0, combined, platformCipher.Length, 16);
        Expect(ToHex(mine) == ToHex(combined), "managed GCM agrees with .NET AesGcm on 1234 bytes");

        byte[] bad = (byte[])sealedBytes.Clone();
        bad[0] ^= 1;
        Expect(!TelemetryGcm.Open(key, iv, aad, bad, out opened) && opened == null, "flipped ciphertext bit rejected");
        bad = (byte[])sealedBytes.Clone();
        bad[bad.Length - 1] ^= 1;
        Expect(!TelemetryGcm.Open(key, iv, aad, bad, out opened), "flipped tag bit rejected");
        Expect(!TelemetryGcm.Open(key, iv, new byte[] { 1 }, sealedBytes, out opened), "different AAD rejected");
        Expect(TelemetryGcm.Seal(new byte[16], new byte[12], null, null) == null, "16-byte key refused");
        Expect(TelemetryGcm.Seal(new byte[32], new byte[8], null, null) == null, "8-byte nonce refused");
    }

    // ---- contract --------------------------------------------------------------------------------

    private static void UnconfiguredIsSilent()
    {
        Action<TelemetryConfig>[] breakers =
        {
            c => c.Endpoint = "", c => c.Endpoint = "http://insecure.example.test", c => c.Key = "", c => c.Key = "short",
            c => c.App = "", c => c.App = "Has Capitals", c => c.Platform = "plan9", c => c.Environment = "prod", c => c.Kid = "bad kid!",
            c => c.Policy = "always", c => c.Policy = "",
        };
        foreach (Action<TelemetryConfig> breaker in breakers)
        {
            var store = new MemoryStore();
            TelemetryClient t = Make(Config(breaker), store);
            t.SetConsent(true);
            t.Foreground();
            Expect(!t.Available && !t.Consent && !t.Track("level_complete"), "invalid config is a silent no-op");
            Expect(store.Saves == 0 && t.PrepareBatch() == null, "nothing stored or sent without config");
        }
        // Dev builds and forks have no config: even a leftover state file from a configured build is ignored.
        var leftover = new MemoryStore { Text = "{\"schema\":1,\"consent\":true,\"install_id\":\"00000001-0000-4000-8000-000000000001\",\"queue\":[]}" };
        TelemetryClient dark = Make(Config(c => c.Endpoint = ""), leftover);
        dark.Foreground();
        Expect(!dark.Consent && dark.InstallIdForPrivacy == "" && dark.Pending == 0 && leftover.Saves == 0,
            "without config a saved state is neither used nor rewritten");
        var empty = new TelemetryClient(null, null);
        empty.SetConsent(true);
        Expect(!empty.Available && !empty.Consent, "null config is silent");
    }

    // Owner decision 2026-12-19: a configured build is on at first launch, with no prompt.
    private static void DefaultOnFirstLaunch()
    {
        Expect(new TelemetryConfig().Policy == TelemetryClient.DefaultOn, "default_on is the default policy");
        var store = new MemoryStore();
        TelemetryClient t = Make(Config(), store);
        Expect(t.Available && t.Consent && !t.OptedOut, "first launch of a configured build is on without any prompt");
        Expect(IsV4(t.InstallIdForPrivacy), "first launch creates a random install id");
        Expect(string.Join(",", Names(store.Text)) == "first_open", "first launch queues first_open and nothing else");
        t.Foreground();
        Expect(string.Join(",", Names(store.Text)) == "first_open,session_start", "the session starts at once");
        string install = t.InstallIdForPrivacy;
        TelemetryClient again = Make(Config(), store, Start + 60000);
        Expect(again.Consent && again.InstallIdForPrivacy == install, "a restart keeps the same install id");
        Expect(Names(store.Text).FindAll(n => n == "first_open").Count == 1, "first_open is sent once per install, not per launch");
        // A state file from before the decision (consent off, no recorded opt-out) is a first launch too,
        // as in shared/foundry-telemetry/telemetry_core.gd. Store builds never shipped that file.
        TelemetryClient legacy = Make(Config(), new MemoryStore { Text = "{\"schema\":1,\"consent\":false,\"install_id\":\"\",\"queue\":[]}" });
        Expect(legacy.Consent && legacy.Pending == 1, "a file without a recorded choice starts on");
    }

    // The Settings switch: off wipes the queue and install id and stays off; on again is a new install.
    private static void OptOutStaysOffAcrossLaunches()
    {
        var store = new MemoryStore();
        TelemetryClient t = Make(Config(), store);
        t.Foreground();
        t.Track("level_complete", new Dictionary<string, object> { { "level", 2 } });
        string oldInstall = t.InstallIdForPrivacy;
        t.SetConsent(false);
        var saved = (Dictionary<string, object>)TelemetryJson.Parse(store.Text);
        Expect((bool)saved["opted_out"] && !(bool)saved["consent"], "the opt-out is stored");
        Expect((string)saved["install_id"] == "" && ((List<object>)saved["queue"]).Count == 0 && !store.Text.Contains(oldInstall),
            "the file keeps only the choice: no install id, no events");
        for (int launch = 1; launch <= 3; launch++)
        {
            TelemetryClient next = Make(Config(), store, Start + launch * Day);
            next.Foreground(); next.Heartbeat(); next.Background();
            Expect(!next.Consent && next.OptedOut && next.Pending == 0 && next.InstallIdForPrivacy == "",
                "still off at launch " + launch);
            Expect(!next.Track("level_complete") && next.PrepareBatch() == null && next.NextDelayMs() == -1,
                "nothing tracked, queued or sent after the opt-out, launch " + launch);
        }
        Expect(!store.Text.Contains("first_open") && !store.Text.Contains("session_start"), "no event reaches the disk while off");
        TelemetryClient back = Make(Config(), store, Start + 5 * Day);
        back.SetConsent(true);
        Expect(back.Consent && !back.OptedOut && IsV4(back.InstallIdForPrivacy) && back.InstallIdForPrivacy != oldInstall,
            "switching on again creates a new install id");
        Expect(string.Join(",", Names(store.Text)) == "first_open", "switching on again queues first_open");
        Expect(!(bool)((Dictionary<string, object>)TelemetryJson.Parse(store.Text))["opted_out"], "the opt-out marker is cleared");
        TelemetryClient after = Make(Config(), store, Start + 6 * Day);
        Expect(after.Consent && after.InstallIdForPrivacy == back.InstallIdForPrivacy, "on again survives a restart");
    }

    // The opt_in policy is kept for parity with the Godot kit; Mosselora's build step writes default_on.
    private static void OptInPolicyStaysOff()
    {
        var store = new MemoryStore();
        TelemetryClient t = Make(OptInConfig(), store);
        Expect(t.Available && !t.Consent, "opt_in: configured but consent is off");
        t.Foreground(); t.Heartbeat(); t.Background();
        Expect(!t.Track("level_complete", new Dictionary<string, object> { { "level", 3 } }), "track refused before consent");
        Expect(store.Saves == 0 && t.Pending == 0 && t.NextDelayMs() == -1 && t.PrepareBatch() == null, "nothing written, scheduled or sent before consent");
        Expect(t.InstallIdForPrivacy == "", "no install id before consent");
    }

    private static void LifecycleEvents()
    {
        var store = new MemoryStore();
        TelemetryClient t = Make(Config(), store);
        t.SetConsent(true);
        Expect(string.Join(",", Names(store.Text)) == "first_open", "consent creates first_open");
        t.Foreground(); t.Foreground();
        Expect(string.Join(",", Names(store.Text)) == "first_open,session_start", "one session_start");
        clock += 90 * 1000;
        t.Background(); t.Background();
        Expect(string.Join(",", Names(store.Text)) == "first_open,session_start,session_end", "one session_end");
        var events = (List<object>)((Dictionary<string, object>)TelemetryJson.Parse(store.Text))["queue"];
        var end = (Dictionary<string, object>)events[2];
        var endProps = (Dictionary<string, object>)end["props"];
        Expect(endProps.Count == 1 && (double)endProps["duration_seconds"] == 90.0, "session_end carries the rounded duration only");
        var begin = (Dictionary<string, object>)events[1];
        Expect((string)begin["session_id"] != "" && (string)begin["session_id"] == (string)end["session_id"], "session id shared by session events");
        Expect((string)((Dictionary<string, object>)events[0])["session_id"] == "", "first_open has no session id");
        t.Foreground();
        events = (List<object>)((Dictionary<string, object>)TelemetryJson.Parse(store.Text))["queue"];
        Expect((string)((Dictionary<string, object>)events[3])["session_id"] != (string)begin["session_id"], "new session, new random id");
    }

    private static void Allowlists()
    {
        var store = new MemoryStore();
        TelemetryClient t = Make(Config(), store);
        t.SetConsent(true);
        Expect(!t.Track("session_start"), "lifecycle names cannot be forged by the game");
        Expect(!t.Track("purchase_completed", new Dictionary<string, object> { { "amount_minor", 99 } }), "monetisation event not allowlisted");
        Expect(!t.Track("Not a code!") && !t.Track("player_typed_this"), "malformed and unknown events refused");
        t.AllowEvents(new[] { "garden_visit", "bad name" });
        Expect(t.Track("garden_visit") && !t.Track("bad name"), "game may allowlist its own coarse event, malformed ignored");
        Expect(t.Track("level_complete", new Dictionary<string, object>
        {
            { "level", 12 }, { "result", "win" }, { "feature", "hint" }, { "player_name", "Alice" }, { "email", "a@b.c" },
            { "note", "free text here" }, { "step", "two words" }, { "duration_seconds", 41.5 }, { "currency", "USD" }, { "amount_minor", 99 },
        }), "allowlisted event queued");
        Dictionary<string, object> p = LastProps(store);
        Expect((double)p["level"] == 12 && (string)p["result"] == "win" && (string)p["feature"] == "hint" && (double)p["duration_seconds"] == 41.5, "allowlisted props kept");
        Expect(!p.ContainsKey("player_name") && !p.ContainsKey("email") && !p.ContainsKey("note"), "unlisted props dropped");
        Expect(!p.ContainsKey("step") && !p.ContainsKey("currency") && !p.ContainsKey("amount_minor"), "free text and money props dropped");
        t.Track("level_complete", new Dictionary<string, object> { { "level", "twelve" } });
        Expect(LastProps(store).Count == 0, "level must be numeric");
        t.Track("level_complete", new Dictionary<string, object> { { "level", double.NaN }, { "duration_ms", double.PositiveInfinity }, { "result", true }, { "feature", 1e13 } });
        Dictionary<string, object> flags = LastProps(store);
        Expect(flags.Count == 1 && (bool)flags["result"], "non-finite and huge numbers dropped, booleans kept");
        var many = new Dictionary<string, object>();
        foreach (string k in TelemetryClient.AllowedProps) many[k] = Array.IndexOf(new[] { "level", "duration_seconds", "duration_ms", "step", "dropped_count" }, k) >= 0 ? (object)1 : "x";
        t.Track("level_complete", many);
        Expect(LastProps(store).Count <= 8, "at most 8 props");
        t.Track("level_complete", new Dictionary<string, object> { { "result", new string('a', 65) } });
        Expect(LastProps(store).Count == 0, "over-long string dropped");
    }

    private static Dictionary<string, object> LastProps(MemoryStore store)
    {
        var events = (List<object>)((Dictionary<string, object>)TelemetryJson.Parse(store.Text))["queue"];
        return (Dictionary<string, object>)((Dictionary<string, object>)events[events.Count - 1])["props"];
    }

    private static void EnvelopeAndServerRules()
    {
        TelemetryClient t = Make(Config(), new MemoryStore());
        t.SetConsent(true);
        t.Foreground();
        t.Track("level_complete", new Dictionary<string, object> { { "level", 4 } });
        Expect(t.NextDelayMs() >= 3000, "first send waits for the batching delay");
        TelemetryBatch batch = t.PrepareBatch();
        Expect(batch != null && t.EndpointUrl == "https://telemetry.example.test/v1/ingest", "request targets /v1/ingest");
        string body = t.Seal(batch);
        Dictionary<string, object> inner = ServerOpen(body);
        Expect((string)inner["app"] == "com.example.testgame" && (string)inner["environment"] == "production" && (string)inner["platform"] == "android", "app, environment, platform");
        Expect((string)inner["version"] == "1.2.3" && (string)inner["os"] == "14" && (string)inner["device"] == "mobile" && (string)inner["locale"] == "en-US", "coarse metadata only");
        var allowedTop = new List<string> { "app", "environment", "platform", "version", "os", "device", "locale", "sdk_version", "events" };
        foreach (string k in inner.Keys) Expect(allowedTop.Contains(k), "no unexpected top-level field: " + k);
        var events = (List<object>)inner["events"];
        Expect(events.Count == 3 && string.Join(",", EventNames(inner)) == "first_open,session_start,level_complete", "events in order");
        var allowedEvent = new List<string> { "id", "install_id", "session_id", "name", "occurred_at", "props" };
        foreach (object o in events)
        {
            var e = (Dictionary<string, object>)o;
            foreach (string k in e.Keys) Expect(allowedEvent.Contains(k), "no unexpected event field: " + k);
            Expect(IsV4((string)e["id"]) && IsV4((string)e["install_id"]), "server accepts uuids");
            Expect((double)e["occurred_at"] <= clock + 300000 && (double)e["occurred_at"] >= clock - 7 * Day, "server accepts timestamp");
        }
        Expect(!body.Contains("example.testgame") && !body.Contains("level_complete"), "body is encrypted");
        t.FinishFlight(batch, 202, "", "{\"accepted\":3,\"duplicates\":0}");
        Expect(t.Pending == 0 && t.NextDelayMs() == -1, "202 clears queue and schedule");
        Expect(TelemetryEnvelope.Build(new byte[] { 1 }, "AAAA", "v1", new byte[12]) == null, "wrong key length refused");
    }

    private static bool IsV4(string s)
    {
        return System.Text.RegularExpressions.Regex.IsMatch(s, "^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$");
    }

    private static void RetryKeepsIdsAndBacksOff()
    {
        TelemetryClient t = Make(Config(), new MemoryStore());
        t.SetConsent(true);
        t.Foreground();
        TelemetryBatch first = t.PrepareBatch();
        var idsBefore = new List<string>(first.Ids);
        Expect(t.PrepareBatch() == null, "only one request in flight");
        t.FinishFlight(first, 503);
        long delay = t.NextDelayMs();
        Expect(delay >= 2000 && delay <= 3000, "first backoff about 2 seconds plus jitter (" + delay + ")");
        Expect(t.PrepareBatch() == null, "no retry before the backoff passed");
        clock += 3500;
        TelemetryBatch second = t.PrepareBatch();
        Expect(second != null && string.Join(",", second.Ids) == string.Join(",", idsBefore), "retry preserves event ids");
        t.FinishFlight(second, 0);
        Expect(t.NextDelayMs() >= 4000, "second failure doubles the backoff");
        for (int i = 0; i < 30; i++)
        {
            clock += 4 * 3600 * 1000L;
            TelemetryBatch b = t.PrepareBatch();
            if (b == null) break;
            t.FinishFlight(b, 503);
        }
        Expect(t.NextDelayMs() <= 3601000, "backoff capped at one hour plus jitter");
        clock += 3601000;
        t.FinishFlight(t.PrepareBatch(), 202);
        Expect(t.Pending == 0, "recovers after the outage");
    }

    private static void RetryAfterAndPermanentErrors()
    {
        var store = new MemoryStore();
        TelemetryClient t = Make(Config(), store);
        t.SetConsent(true);
        t.Foreground();
        t.FinishFlight(t.PrepareBatch(), 429, "120");
        Expect(t.NextDelayMs() >= 120000 && t.Pending == 2, "429 honours Retry-After and keeps events");
        clock += 120001;
        t.FinishFlight(t.PrepareBatch(), 429, "garbage");
        Expect(t.NextDelayMs() >= 60000, "429 with an unusable header waits 60 seconds");
        clock += 60001;
        t.FinishFlight(t.PrepareBatch(), 429, "999999999");
        Expect(t.NextDelayMs() <= 86400000, "Retry-After capped at one day");
        clock += 86400001;
        t.FinishFlight(t.PrepareBatch(), 400);
        Expect(t.Pending == 0, "400 drops the batch instead of retrying forever");
        t.Track("level_complete", new Dictionary<string, object> { { "level", 1 } });
        clock += 10000;
        TelemetryBatch batch = t.PrepareBatch();
        Dictionary<string, object> inner = ServerOpen(t.Seal(batch));
        Expect(EventNames(inner).Contains("telemetry_queue_loss"), "dropped events reported once as telemetry_queue_loss");
        foreach (object o in (List<object>)inner["events"])
        {
            var e = (Dictionary<string, object>)o;
            if ((string)e["name"] == "telemetry_queue_loss") Expect((double)((Dictionary<string, object>)e["props"])["dropped_count"] == 2.0, "loss count is exact");
        }
        t.FinishFlight(batch, 202, "", "{\"accepted\":2,\"rejected\":1}");
        Expect(t.Pending == 0, "202 with rejected events still clears the batch");
    }

    private static void QueueBounds()
    {
        var store = new MemoryStore();
        TelemetryClient t = Make(Config(), store);
        t.SetConsent(true);
        for (int i = 0; i < 600; i++) t.Track("level_complete", new Dictionary<string, object> { { "level", i } });
        Expect(t.Pending <= 500, "queue capped at 500 events (" + t.Pending + ")");
        Expect((double)LastProps(store)["level"] == 599.0, "oldest dropped first, newest kept");
        var fat = new Dictionary<string, object>();
        foreach (string k in new[] { "feature", "source", "achievement", "result", "reason", "error_code" }) fat[k] = new string('v', 64);
        var bigStore = new MemoryStore();
        TelemetryClient big = Make(Config(), bigStore);
        big.SetConsent(true);
        for (int i = 0; i < 500; i++) big.Track("level_complete", fat);
        Expect(Encoding.UTF8.GetByteCount(bigStore.Text) < 262144 + 1024, "persisted state stays near 256 KiB (" + Encoding.UTF8.GetByteCount(bigStore.Text) + " bytes)");
        Expect(big.Pending < 500 && big.Pending > 100, "byte bound trimmed the oldest events (" + big.Pending + " kept)");
    }

    private static void PruneAfterSevenDays()
    {
        TelemetryClient t = Make(Config(), new MemoryStore());
        t.SetConsent(true);
        clock += 3 * Day;
        t.Track("level_complete", new Dictionary<string, object> { { "level", 1 } });
        clock += 5 * Day;
        Dictionary<string, object> inner = ServerOpen(t.Seal(t.PrepareBatch()));
        List<string> names = EventNames(inner);
        Expect(!names.Contains("first_open") && names.Contains("level_complete"), "events older than 7 days pruned before sending");
    }

    private static void OptOutClearsEverything()
    {
        var store = new MemoryStore();
        TelemetryClient t = Make(Config(), store);
        t.SetConsent(true);
        t.Foreground();
        string oldInstall = t.InstallIdForPrivacy;
        TelemetryBatch inAir = t.PrepareBatch();
        int gen = t.Generation;
        t.SetConsent(false);
        Expect(!t.Consent && t.Pending == 0 && t.InstallIdForPrivacy == "", "opt-out clears queue and install id");
        var saved = (Dictionary<string, object>)TelemetryJson.Parse(store.Text);
        Expect((bool)saved["consent"] == false && (string)saved["install_id"] == "" && ((List<object>)saved["queue"]).Count == 0, "persisted state holds no ids or events");
        Expect((bool)saved["opted_out"] && t.OptedOut, "persisted state records the opt-out");
        Expect(!store.Text.Contains(oldInstall), "old install id gone from disk");
        t.FinishFlight(inAir, 429, "30");
        Expect(t.NextDelayMs() == -1 && t.PrepareBatch() == null, "in-flight response after opt-out ignored");
        Expect(t.Generation == gen + 1, "withdrawal bumps the generation");
        Expect(!t.Track("level_complete", new Dictionary<string, object> { { "level", 1 } }), "no tracking after opt-out");
        t.SetConsent(true);
        Expect(t.InstallIdForPrivacy != oldInstall && t.Pending == 1, "re-enabling rotates the install id");
    }

    private static void UtcRollover()
    {
        var store = new MemoryStore();
        TelemetryClient t = Make(Config(), store, 1797206390000L); // 2026-12-13T23:59:50Z
        t.SetConsent(true);
        t.Foreground();
        t.Heartbeat();
        Expect(!Names(store.Text).Contains("active_day"), "no active_day within the same UTC day");
        clock += 20000;
        t.Heartbeat(); t.Heartbeat();
        Expect(Names(store.Text).FindAll(n => n == "active_day").Count == 1, "exactly one active_day across the UTC rollover");
        t.Background();
        clock += 2 * Day;
        t.Heartbeat();
        Expect(Names(store.Text).FindAll(n => n == "active_day").Count == 1, "heartbeat while backgrounded emits nothing");
    }

    private static void Persistence()
    {
        var store = new MemoryStore();
        TelemetryClient a = Make(Config(), store);
        a.SetConsent(true);
        a.Foreground();
        a.Track("level_complete", new Dictionary<string, object> { { "level", 7 } });
        string install = a.InstallIdForPrivacy;
        string savedBefore = store.Text;
        TelemetryClient b = Make(Config(), store, Start + 60000);
        Expect(b.Consent && b.InstallIdForPrivacy == install && b.Pending == 3, "consent, install id and queue survive a restart");
        b.Background(); // not active after a restart: no session_end for a session this process never started
        Expect(b.Pending == 3, "a restarted client has no phantom session to end");
        string tampered = savedBefore.Replace("\"queue\":[", "\"queue\":[{\"id\":\"not-a-uuid\",\"name\":\"x y\"},\"garbage\",");
        TelemetryClient c = Make(Config(), new MemoryStore { Text = tampered }, Start + 60000);
        Expect(c.Pending == 3, "invalid persisted events are discarded");
        Expect(!Make(OptInConfig(), new MemoryStore { Text = "{not json" }).Consent, "opt_in: corrupt file means no consent");
        Expect(!Make(OptInConfig(), new MemoryStore { Text = "{\"consent\":true,\"install_id\":\"nope\",\"queue\":[]}" }).Consent, "opt_in: corrupt install id means no consent");
        Expect(Make(OptInConfig(), new MemoryStore()).Available && !Make(OptInConfig(), new MemoryStore()).Consent, "opt_in: fresh install starts disabled but available");
        TelemetryClient corrupt = Make(Config(), new MemoryStore { Text = "{\"consent\":true,\"install_id\":\"nope\",\"queue\":[{\"id\":\"x\"}]}" });
        Expect(corrupt.Consent && IsV4(corrupt.InstallIdForPrivacy) && corrupt.Pending == 1, "default_on: a corrupt file starts fresh with a new id and only first_open");
    }

    private static void BatchLimits()
    {
        TelemetryClient t = Make(Config(), new MemoryStore());
        t.SetConsent(true);
        for (int i = 0; i < 40; i++) t.Track("level_complete", new Dictionary<string, object> { { "level", i } });
        TelemetryBatch req = t.PrepareBatch();
        Expect(req.Ids.Count == 25, "at most 25 events per batch");
        t.FinishFlight(req, 202);
        Expect(t.Pending == 16, "the rest waits for the next batch");
        var fat = new Dictionary<string, object>();
        foreach (string k in new[] { "feature", "source", "achievement", "result", "reason", "error_code" }) fat[k] = new string('v', 64);
        TelemetryClient big = Make(Config(), new MemoryStore());
        string longName = new string('n', 64);
        big.SetConsent(true);
        big.Foreground();
        big.AllowEvents(new[] { longName });
        for (int i = 0; i < 25; i++) big.Track(longName, fat);
        Dictionary<string, object> inner = ServerOpen(big.Seal(big.PrepareBatch()));
        int count = ((List<object>)inner["events"]).Count;
        Expect(count >= 1 && count < 25, "batch shrinks to fit 16 KiB (" + count + " events)");
    }

    private static void DefaultHooksAreRandomV4()
    {
        var store = new MemoryStore();
        var t = new TelemetryClient(Config(), store);
        t.SetConsent(true);
        Expect(IsV4(t.InstallIdForPrivacy), "default uuid generator is v4");
        var u = new TelemetryClient(Config(), new MemoryStore());
        u.SetConsent(true);
        Expect(t.InstallIdForPrivacy != u.InstallIdForPrivacy, "install ids are random per install");
        TelemetryBatch batch = t.PrepareBatch();
        Expect(batch == null || t.Seal(batch).Length > 0, "default nonce hook seals");
    }

    // ---- source audits: compiled in, config decides, first-party only, switch in Settings -----------

    private static void SourceAudits()
    {
        string game = FindGameRoot();
        string glue = Path.Combine(game, "Assets", "Scripts", "Unity", "MosseloraTelemetry.cs");
        Expect(File.Exists(glue), "Unity telemetry glue exists");
        string glueCode = File.ReadAllText(glue);

        // No define is needed any more: the glue and its callers compile into every build.
        foreach (string file in Directory.GetFiles(Path.Combine(game, "Assets"), "*.cs", SearchOption.AllDirectories))
            foreach (string raw in File.ReadAllText(file).Replace("\r", "").Split('\n'))
            {
                string line = raw.Trim();
                Expect(!(line.StartsWith("#if", StringComparison.Ordinal) && line.Contains("EVERGROVE_TELEMETRY")),
                    Path.GetFileName(file) + " still gates telemetry behind a define");
            }
        string settings = File.ReadAllText(Path.Combine(game, "ProjectSettings", "ProjectSettings.asset"));
        Expect(settings.IndexOf("EVERGROVE_TELEMETRY", StringComparison.Ordinal) < 0, "no telemetry define in ProjectSettings");

        // Config decides: without the resource nothing is created, stored or sent.
        int noConfig = glueCode.IndexOf("if (config == null) return;", StringComparison.Ordinal);
        int created = glueCode.IndexOf("new GameObject(", StringComparison.Ordinal);
        Expect(noConfig > 0 && created > noConfig, "the glue returns before creating anything when there is no config");
        Expect(glueCode.Contains("if (!instance.client.Available) { Destroy(host); instance = null; return; }"),
            "invalid config destroys the component");
        Expect(glueCode.Contains("Resources.Load<TextAsset>(ConfigResource)") && glueCode.Contains("\"EvergroveTelemetry\""),
            "config comes only from the build-time EvergroveTelemetry resource");

        // First-party only: every request goes to the configured endpoint, nowhere else.
        int requests = 0;
        foreach (System.Text.RegularExpressions.Match m in System.Text.RegularExpressions.Regex.Matches(glueCode, @"new UnityWebRequest\(([^,]+),"))
        {
            requests++;
            Expect(m.Groups[1].Value.Trim() == "client.EndpointUrl", "the only request target is the configured endpoint");
        }
        Expect(requests == 1, "the glue makes one kind of request");
        Expect(!System.Text.RegularExpressions.Regex.IsMatch(glueCode, "\"https?://"), "no URL is hard-coded in the glue");

        // The switch's opt-out keeps the marker on disk and cancels the send in flight.
        Expect(!glueCode.Contains("store.Delete()"), "opt-out must not delete the file that records the opt-out");
        Expect(glueCode.Contains("instance.activeRequest.Abort()") && glueCode.Contains("instance.client.SetConsent(false)"),
            "opt-out cancels the request in flight and wipes through the client");

        // The Settings switch: next to the other settings, hidden without config, localized.
        string app = UnityAppSource.ReadAll();
        Expect(app.Contains("if (MosseloraTelemetry.Available) UsageStatisticsSwitch(panel.transform);"),
            "the usage statistics switch sits in the settings panel, only when telemetry is available");
        Expect(app.Contains("GameLocalization.Text(\"telemetry_switch\")") && app.Contains("GameLocalization.Text(\"telemetry_about\")"),
            "the switch label and description are localized");
        Expect(app.Contains("MosseloraTelemetry.SetConsent(!MosseloraTelemetry.Consent)") && app.Contains("stateOn: on"),
            "the switch toggles consent and shows its state");
        Expect(GameLocalization.Source("telemetry_switch") == "Share anonymous usage statistics", "switch label text");
        Expect(GameLocalization.Source("telemetry_about").StartsWith("Sends anonymous counts of app opens and play time to our own server.", StringComparison.Ordinal),
            "switch description says what is sent and where");
        Expect(app.Contains("MosseloraTelemetry.Track(\"puzzle_complete\""), "the coarse puzzle_complete event is tracked");

        // Build step: no define plumbing; stages config with the stable id and deletes it in finally.
        string build = File.ReadAllText(Path.Combine(game, "Assets", "Editor", "EvergroveBuild.cs"));
        Expect(!build.Contains("extraScriptingDefines"), "the build no longer passes a telemetry define");
        int stage = build.IndexOf("EvergroveTelemetryBuild.Stage(releaseCandidate, StoreApplicationId);", StringComparison.Ordinal);
        int tryAt = build.IndexOf("            try\n            {", StringComparison.Ordinal);
        int fin = stage < 0 ? -1 : build.IndexOf("            finally\n            {", stage, StringComparison.Ordinal);
        int restore = build.IndexOf("EvergroveTelemetryBuild.Restore();", StringComparison.Ordinal);
        Expect(tryAt > 0 && stage > tryAt && fin > stage && restore > fin, "config is staged inside try and deleted in finally");
        Expect(build.Contains("PlayerSettings.Android.forceInternetPermission = true;"), "Android declares INTERNET for usage statistics");
        Expect(settings.Contains("ForceInternetPermission: 1"), "ProjectSettings requires the INTERNET permission");
        string step = File.ReadAllText(Path.Combine(game, "Assets", "Editor", "EvergroveTelemetryBuild.cs"));
        Expect(step.Contains("\"TELEMETRY_\" + name") && step.Contains("\"EVERGROVE_TELEMETRY_\" + name"),
            "the build step reads TELEMETRY_* with the EVERGROVE_TELEMETRY_* fallback");
        Expect(step.Contains("releaseCandidate ? \"production\" : \"development\""), "release candidates report production");
        Expect(step.Contains("\\\"policy\\\":\\\"default_on\\\""), "the staged config is default-on");
        foreach (string raw in step.Replace("\r", "").Split('\n'))
            if (raw.Contains("Debug.Log"))
                Expect(!System.Text.RegularExpressions.Regex.IsMatch(raw, @"\+\s*key\b"), "the build step never logs the key");

        // The pure core stays pure: no engine, no network, no hardware or advertising identifiers.
        foreach (string name in new[] { "TelemetryClient.cs", "TelemetryGcm.cs", "TelemetryEnvelope.cs", "TelemetryJson.cs" })
        {
            string code = File.ReadAllText(Path.Combine(game, "Assets", "Scripts", "Core", name));
            foreach (string banned in new[] { "UnityEngine", "System.Net", "UnityWebRequest", "deviceUniqueIdentifier", "advertisingIdentifier", "SystemInfo", "PlayerPrefs", "NetworkInterface", "IPAddress" })
                Expect(code.IndexOf(banned, StringComparison.OrdinalIgnoreCase) < 0 || IsOnlyComment(code, banned), name + " must not use " + banned);
        }
        foreach (string banned in new[] { "deviceUniqueIdentifier", "advertisingIdentifier", "SystemInfo.deviceModel", "SystemInfo.deviceName", "UnityEngine.Analytics", "Application.RequestAdvertisingIdentifierAsync" })
            Expect(glueCode.IndexOf(banned, StringComparison.Ordinal) < 0, "glue must not read " + banned);

        // No key, endpoint or generated config is checked in.
        Expect(!File.Exists(Path.Combine(game, "Assets", "Resources", "EvergroveTelemetry.json")), "no generated telemetry config is checked in");
        Expect(!File.Exists(Path.Combine(game, "Assets", "Resources", "EvergroveTelemetry.json.meta")), "no generated telemetry config meta is checked in");
        string gitignore = File.ReadAllText(Path.Combine(game, "..", "..", ".gitignore"));
        Expect(gitignore.Contains("games/evergrove/Assets/Resources/EvergroveTelemetry.json"), "generated telemetry config is git-ignored");
    }

    private static bool IsOnlyComment(string code, string word)
    {
        foreach (string line in code.Replace("\r", "").Split('\n'))
            if (line.IndexOf(word, StringComparison.OrdinalIgnoreCase) >= 0 && !line.TrimStart().StartsWith("//", StringComparison.Ordinal) &&
                !line.TrimStart().StartsWith("///", StringComparison.Ordinal) && !line.TrimStart().StartsWith("*", StringComparison.Ordinal))
                return false;
        return true;
    }

    private static string FindGameRoot()
    {
        foreach (string start in new[] { Directory.GetCurrentDirectory(), AppContext.BaseDirectory })
            for (var dir = new DirectoryInfo(start); dir != null; dir = dir.Parent)
            {
                string game = Path.Combine(dir.FullName, "games", "evergrove");
                if (Directory.Exists(Path.Combine(game, "Assets", "Scripts"))) return game;
                if (Directory.Exists(Path.Combine(dir.FullName, "Assets", "Scripts", "Core"))) return dir.FullName;
            }
        throw new Exception("Could not find games/evergrove from " + Directory.GetCurrentDirectory());
    }
}
