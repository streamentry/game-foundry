import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

# Apple Guideline 2.3.7 rejects subtitles containing price wording, including words
# that mean "open/empty" in puzzle rules but also mean "free" in everyday speech.
PRICE_SUBTITLE_PATTERNS = {
    "en": re.compile(r"\bfree\b", re.I),
    "de": re.compile(r"\bfrei(?:e|en|er|es|em)?\b|\bkostenlos\w*\b|\bgratis\b", re.I),
    "fr": re.compile(r"\blibre(?:s)?\b|\bgratuit\w*\b", re.I),
    "fr-CA": re.compile(r"\blibre(?:s)?\b|\bgratuit\w*\b", re.I),
    "es-ES": re.compile(r"\blibre(?:s)?\b|\bgratis\b|\bgratuit\w*\b", re.I),
    "es-419": re.compile(r"\blibre(?:s)?\b|\bgratis\b|\bgratuit\w*\b", re.I),
    "it": re.compile(r"\bliber[aoie]\b|\bgratuit\w*\b|\bgratis\b", re.I),
    "pt-BR": re.compile(r"\blivre(?:s)?\b|\bgr[áa]tis\b|\bgratuit\w*\b", re.I),
    "pt-PT": re.compile(r"\blivre(?:s)?\b|\bgr[áa]tis\b|\bgratuit\w*\b", re.I),
    "nl": re.compile(r"\bvrij(?:e)?\b|\bgratis\b", re.I),
    "ro": re.compile(r"\bliber[ea]?\b|\bgratuit\w*\b", re.I),
    "eu": re.compile(r"\blibre\b|\bdoan\b", re.I),
    "sk": re.compile(r"\bvoľn[éýá]\b|\bzadarmo\b", re.I),
    "cs": re.compile(r"\bvoln[éýá]\b|\bzdarma\b", re.I),
    "sl": re.compile(r"\bprost[oaie]\b|\bbrezplač\w*\b", re.I),
    "sv": re.compile(r"\bfritt\b|\bfria?\b|\bgratis\b", re.I),
    "da": re.compile(r"\bfrit\b|\bfri[e]?\b|\bgratis\b", re.I),
    "no": re.compile(r"\bfritt\b|\bfri[e]?\b|\bgratis\b", re.I),
    "id": re.compile(r"\bgratis\b|\bbebas\b", re.I),
    "ms": re.compile(r"\bpercuma\b|\bbebas\b", re.I),
    "vi": re.compile(r"\bmiễn phí\b", re.I),
}


class SubtitleNoPriceTermsTests(unittest.TestCase):
    def test_no_localized_subtitles_contain_price_terms(self):
        hits = []
        for path in sorted((ROOT / "games").glob("*/docs/store/i18n/*.json")):
            pat = PRICE_SUBTITLE_PATTERNS.get(path.stem)
            if not pat:
                continue
            with path.open(encoding="utf-8") as fh:
                data = json.load(fh)
            subtitle = data.get("subtitle") or ""
            if len(subtitle) > 30:
                hits.append(f"{path.parents[3].name}/{path.name}: subtitle > 30 chars ({subtitle!r})")
            if pat.search(subtitle):
                hits.append(f"{path.parents[3].name}/{path.name}: 2.3.7 price-risky subtitle ({subtitle!r})")
        self.assertEqual(hits, [])


if __name__ == "__main__":
    unittest.main()
