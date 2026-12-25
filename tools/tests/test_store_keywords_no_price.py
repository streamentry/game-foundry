import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
# "free" in FreeCell is part of the traditional game name ("free cell"), not a price claim.
ALLOWED_FREE_SLUGS = {"freecell-table"}
PRICE_KW_RE = re.compile(
    r"^(free|gratis|kostenlos|gratuit|gratuite|gratuito|gratuita|gratuită|"
    r"discount|sale|cheap|zadarmo|zdarma|miễn phí|percuma|brezplačno|brezplačen|"
    r"無料|免费|免費|무료|бесплатно|безкоштовно|безплатно|δωρεάν|δωρεαν|مجاني|مجاناً|مجانا|رایگان|חינם|مفت|بلامقابل|"
    r"मुफ़्त|मुफ्त|निःशुल्क|निशुल्क|ฟรี|darmowy|darmowe|za darmo|ücretsiz|bedava|ingyenes|tasuta|"
    r"nemokamas|nemokamai|bezmaksas|ilmainen|ilmaiseksi|bepul|бесплатный|бесплатные|бесплатная|"
    r"besplatno|besplatna|besplatan|falas|বিনামূল্যে|இலவசம்|ఉచిత|ఉచితం|സൗജന്യം)$",
    re.I,
)


class StoreKeywordsNoPriceTests(unittest.TestCase):
    def test_en_us_keywords_do_not_include_price_words(self):
        forbidden = {"free", "gratis", "discount", "sale", "cheap"}
        hits = []
        for path in sorted((ROOT / "games").glob("*/docs/store/en-US.json")):
            slug = path.parents[2].name
            with path.open(encoding="utf-8") as fh:
                data = json.load(fh)
            kw = (data.get("apple") or {}).get("keywords") or ""
            tokens = {t.strip().casefold() for t in kw.split(",") if t.strip()}
            bad = tokens & forbidden
            if slug in ALLOWED_FREE_SLUGS:
                bad.discard("free")
            if bad:
                hits.append(f"{slug}: {sorted(bad)}")
        self.assertEqual(hits, [])

    def test_localized_keywords_do_not_include_price_words(self):
        hits = []
        for path in sorted((ROOT / "games").glob("*/docs/store/i18n/*.json")):
            slug = path.parents[3].name
            if slug in ALLOWED_FREE_SLUGS:
                continue
            with path.open(encoding="utf-8") as fh:
                data = json.load(fh)
            kw = data.get("keywords") or ""
            bad = [t.strip() for t in kw.split(",") if t.strip() and PRICE_KW_RE.match(t.strip())]
            if bad:
                hits.append(f"{slug}/{path.name}: {bad}")
        self.assertEqual(hits, [])


if __name__ == "__main__":
    unittest.main()
