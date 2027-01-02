import json
import sys
import unittest
from decimal import Decimal
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from tools.store_catalog.verify_play import price  # noqa: E402


def page(package="example.app", author="Cloudjet Solutions PTE.", **fields):
    data = {"@type": "SoftwareApplication", "url": f"https://play.google.com/store/apps/details?id={package}",
            "author": {"name": author}, "offers": [{"priceCurrency": "USD", "price": "0",
            "availability": "https://schema.org/InStock", **fields}]}
    return '<script type="application/ld+json">' + json.dumps(data) + '</script>'


class PlayPrices(unittest.TestCase):
    def test_numeric_offers(self):
        self.assertEqual(price(page(), "example.app"), 0)
        self.assertEqual(price(page(price="3.99"), "example.app"), Decimal("3.99"))

    def test_unknown_is_not_free(self):
        for html in ("", page() * 2, page("other.app"), page(author="Other"), page(priceCurrency="EUR"),
                     page(availability="sold out"), page(price="-1"), page(price="NaN")):
            with self.subTest(html=html), self.assertRaises(ValueError):
                price(html, "example.app")


if __name__ == "__main__":
    unittest.main()
