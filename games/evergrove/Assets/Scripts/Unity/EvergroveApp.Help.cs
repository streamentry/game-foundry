using System;
using System.Collections.Generic;
using Evergrove.Core;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.UI;
#if ENABLE_INPUT_SYSTEM
using UnityEngine.InputSystem.UI;
#endif
namespace Evergrove.UnityClient
{
    public sealed partial class EvergroveApp
    {
        // I438: one "?" in the same top corner of every play screen. It opens a calm sheet
        // that teaches by picture (three steps), names every mark on the board, and explains
        // the last hint with the squares it used. Nothing here is a wall of rules before play:
        // the game still opens straight onto the water, and the sheet is one tap away.

        private GameObject helpSheet;
        private RectTransform helpContent;
        private ScrollRect helpScroll;
        private GameObject helpReturnFocus;
        private GameObject lastHelpToken;   // the "?" that opened the page, hidden while it is open
        private GameObject hiddenHelpToken;

        internal const float HelpInset = 14f, HelpSize = 48f;

        // A round parchment token with the question mark drawn in the reading direction.
        // The caption is spoken only, so the visible screen keeps one small mark, not a word.
        private Button HelpToken(Transform parent, bool insideSafeArea, Action open, float rightInset = HelpInset)
        {
            var node = Node("Help", parent);
            var rect = node.GetComponent<RectTransform>();
            if (insideSafeArea)
            {
                Rect safe = Screen.safeArea;
                float w = Mathf.Max(1, Screen.width), h = Mathf.Max(1, Screen.height);
                rect.anchorMin = rect.anchorMax = new Vector2(safe.xMax / w, safe.yMax / h);
            }
            else rect.anchorMin = rect.anchorMax = Vector2.one;
            rect.pivot = Vector2.one;
            rect.sizeDelta = new Vector2(HelpSize, HelpSize);
            rect.anchoredPosition = new Vector2(-rightInset, -HelpInset);

            var image = node.AddComponent<Image>();
            Image plaque = MosseloraArt.Medallion(image, MosseloraTheme.QuietAction);
            if (plaque == null) MosseloraArt.Round(image, MosseloraTheme.QuietAction, Mathf.RoundToInt(HelpSize / 2f));
            MosseloraArt.Lift(plaque != null ? plaque : image, 2f, 0.12f);
            var button = node.AddComponent<Button>();
            button.targetGraphic = plaque != null ? plaque : image;
            button.colors = PressTint();
            button.onClick.AddListener(() =>
            {
                // A real focus move, so closing the page returns here (I438).
                if (EventSystem.current != null) EventSystem.current.SetSelectedGameObject(node);
                open();
            });
            PressSquash.Add(node);
            lastHelpToken = node;

            Text glyph = Label(node.transform, "Glyph", GameLocalization.IsRtl(GameLocalization.Current) ? "؟" : "?",
                26, 0, Ink, TextAnchor.MiddleCenter);
            Emphasize(glyph);
            glyph.raycastTarget = false;
            Fill(glyph.rectTransform);

            Text caption = Label(node.transform, "Caption", GameLocalization.Text("help"),
                14, 0, new Color(Ink.r, Ink.g, Ink.b, 0f), TextAnchor.MiddleCenter);
            caption.GetComponent<LayoutElement>().ignoreLayout = true;
            Fill(caption.rectTransform);
            LongPressCaption.Attach(node, caption.text, caption.font); // the same hold-to-see name as every icon
            return button;
        }

        private void OpenHelp()
        {
            if (world == null || canvasRoot == null) return;
            bool replacing = helpSheet != null;
            RetireHelp(replacing);
            helpReturnFocus = EventSystem.current != null ? EventSystem.current.currentSelectedGameObject : null;
            if (helpReturnFocus == null && lastHelpToken != null && lastHelpToken.activeInHierarchy)
                helpReturnFocus = lastHelpToken;
            // The close X takes the "?" place while the page is open; the opener comes back on close.
            hiddenHelpToken = helpReturnFocus != null && helpReturnFocus.name == "Help" ? helpReturnFocus : null;
            if (hiddenHelpToken != null) hiddenHelpToken.SetActive(false);
            Transform host = titleScreen != null ? titleScreen.transform : (Transform)canvasRoot;
            helpSheet = BuildSheet(host, "Help", CloseHelp, out helpContent, out helpScroll);
            SheetClose(helpContent, "Close help", CloseHelp);
            BuildHelpPages(helpContent);
            SheetMotion.Show(helpSheet, SheetEdge.For("Help"), ReducedMotion, null, replacing);
            helpSheet.transform.SetAsLastSibling();
            FitSheet(helpSheet, "Help panel");
            Canvas.ForceUpdateCanvases();
            LayoutRebuilder.ForceRebuildLayoutImmediate(helpContent);
            FitSheetToPages(helpSheet, helpContent);
            if (helpScroll != null) helpScroll.verticalNormalizedPosition = 1f;
            semanticsDirty = true;
        }

        internal void CloseHelp()
        {
            RetireHelp(false);
            // The sheet closes back to the tap that opened it (I438).
            GameObject back = helpReturnFocus;
            helpReturnFocus = null;
            if (hiddenHelpToken != null)
            {
                hiddenHelpToken.SetActive(true);
                hiddenHelpToken = null;
            }
            if (EventSystem.current != null && back != null && back.activeInHierarchy)
                EventSystem.current.SetSelectedGameObject(back);
        }

        private void RetireHelp(bool replacing)
        {
            RetireSheet(helpSheet, "Help", replacing);
            helpSheet = null;
            helpContent = null;
            helpScroll = null;
            semanticsDirty = true;
        }

        private void BuildHelpPages(RectTransform pages)
        {
            Text title = Label(pages, "Help title", GameLocalization.Text("help_title"), 26, 0, Ink,
                TextAnchor.MiddleCenter);
            Emphasize(title);

            Puzzle puzzle = world.CurrentPuzzle;
            // Three steps, each a real board piece and its verb. The pictures are the same
            // pipe graphic the board uses, so the lesson and the play surface match exactly.
            HelpStep(pages, "Turn a tile", PipeKind.Corner, 1, false, MosseloraArt.IconTap,
                GameLocalization.Text("help_turn"), MosseloraTheme.WaterAction);
            HelpStep(pages, "Join the water", PipeKind.Straight, 1, true, MosseloraArt.Droplet,
                GameLocalization.Text("help_join"), MosseloraTheme.WaterAction);
            HelpStep(pages, "Reach the garden", PipeKind.End, 1, true, MosseloraArt.Sprout,
                GameLocalization.Text("help_reach"), MosseloraTheme.LeafAction);

            Text keyTitle = Label(pages, "Key title", GameLocalization.Text("help_key"), 22, 0, Ink,
                TextAnchor.MiddleCenter);
            Emphasize(keyTitle);
            HelpSpringKey(pages, GameLocalization.Text("help_spring"));
            HelpGardenKey(pages, GameLocalization.Text("help_garden"));
            HelpRootedKey(pages, GameLocalization.Text("help_rooted"));
            HelpOpenEndKey(pages, GameLocalization.Text("help_open"));
            HelpIconKey(pages, MosseloraArt.IconHint, GameLocalization.Text("help_clue"), MosseloraTheme.HintRing);
            HelpIconKey(pages, MosseloraArt.IconTap, GameLocalization.Text("help_tap"), Ink);
            HelpIconKey(pages, MosseloraArt.Droplet, GameLocalization.Text("help_water"), MosseloraTheme.WaterAction);

            // "Why?" only when a hint has something honest to explain; a dead question is worse
            // than none. The same reason that the hint spoke, with the squares it used ringed.
            int tile = world.HintTile;
            if (puzzle != null && tile >= 0 && tile < puzzle.CellCount && world.HintStep >= 0)
            {
                HintKind kind = HintReason.KindOf(puzzle, world.Rotations, tile);
                Text whyTitle = Label(pages, "Why title", GameLocalization.Text("help_why"), 22, 0, Ink,
                    TextAnchor.MiddleCenter);
                Emphasize(whyTitle);
                if (kind != HintKind.None)
                {
                    HelpWhyBoard(pages, puzzle, world.Rotations, HintReason.Points(puzzle, world.Rotations, tile));
                    Text why = Label(pages, "Why line", GameLocalization.Text(
                        kind == HintKind.Edge ? "why_edge" :
                        kind == HintKind.Neighbour ? "why_neighbour" : "why_join"), 17, 0, Ink,
                        TextAnchor.MiddleCenter);
                    Emphasize(why);
                }
                else
                {
                    Text none = Label(pages, "Why none", GameLocalization.Text("help_none"), 17, 0,
                        MosseloraTheme.SecondaryInk, TextAnchor.MiddleCenter);
                    Emphasize(none);
                }
            }
        }

        // One step: a painted square holding the genuine pipe piece, a small badge for the
        // verb (tap, water, sprout), and the shortest possible label.
        private void HelpStep(Transform parent, string name, PipeKind kind, int rotation, bool wet,
                              string badge, string caption, Color badgeTint)
        {
            var row = Node(name + " step", parent);
            var layout = row.AddComponent<HorizontalLayoutGroup>();
            layout.spacing = 12;
            layout.padding = new RectOffset(6, 6, 4, 4);
            layout.childAlignment = TextAnchor.MiddleLeft;
            layout.childControlWidth = layout.childControlHeight = true;
            layout.childForceExpandWidth = false;
            layout.childForceExpandHeight = false;
            HelpTile(row.transform, kind, rotation, wet, 66f, badge, badgeTint);
            Text label = Label(row.transform, "Step words", caption, 19, 0, Ink, TextAnchor.MiddleLeft);
            Emphasize(label);
            label.GetComponent<LayoutElement>().flexibleWidth = 1f;
        }

        private void HelpTile(Transform parent, PipeKind kind, int rotation, bool wet, float size,
                              string badge, Color badgeTint)
        {
            var tile = Node("Step picture", parent);
            var layout = tile.AddComponent<LayoutElement>();
            layout.minWidth = layout.preferredWidth = size;
            layout.minHeight = layout.preferredHeight = size;
            var body = tile.AddComponent<Image>();
            MosseloraArt.Round(body, MosseloraTheme.CardFill, 12);
            MosseloraArt.Edge(tile.transform, MosseloraTheme.CardEdge, 12);
            body.raycastTarget = false;
            var pipeNode = Node("Piece", tile.transform);
            Fill(pipeNode.GetComponent<RectTransform>());
            var rect = pipeNode.GetComponent<RectTransform>();
            rect.offsetMin = new Vector2(7f, 7f);
            rect.offsetMax = new Vector2(-7f, -7f);
            var pipe = pipeNode.AddComponent<PipeGraphic>();
            pipe.Configure(kind, rotation, wet, false, 0);
            if (badge != null) HelpBadge(tile.transform, badge, badgeTint);
        }

        private void HelpBadge(Transform parent, string icon, Color tint)
        {
            Sprite sprite = MosseloraArt.Load(icon);
            if (sprite == null) return;
            var node = Node("Step verb", parent);
            node.AddComponent<LayoutElement>().ignoreLayout = true;
            var rect = node.GetComponent<RectTransform>();
            rect.anchorMin = rect.anchorMax = new Vector2(1f, 0f);
            rect.pivot = new Vector2(1f, 0f);
            rect.sizeDelta = new Vector2(27f, 27f);
            rect.anchoredPosition = new Vector2(-2f, -2f);
            var disc = node.AddComponent<Image>();
            MosseloraArt.Round(disc, MosseloraTheme.CardFill, 14);
            MosseloraArt.Edge(node.transform, MosseloraTheme.CardEdge, 14);
            disc.raycastTarget = false;
            var glyph = MosseloraArt.Ornament(node.transform, "Verb icon", sprite, new Vector2(0.5f, 0.5f),
                new Vector2(0.5f, 0.5f), new Vector2(17f, 17f), Vector2.zero);
            if (glyph != null) glyph.color = tint;
        }

        // The key: the exact marks the board can show, drawn with the same methods the board
        // uses. Every row is a picture first and at most four words second.
        private void HelpKeyRow(Transform parent, string name, Action<RectTransform> draw, string caption)
        {
            var row = Node(name, parent);
            var layout = row.AddComponent<HorizontalLayoutGroup>();
            layout.spacing = 12;
            layout.padding = new RectOffset(6, 6, 2, 2);
            layout.childAlignment = TextAnchor.MiddleLeft;
            layout.childControlWidth = layout.childControlHeight = true;
            layout.childForceExpandWidth = false;
            layout.childForceExpandHeight = false;
            var box = Node("Key picture", row.transform);
            var boxLayout = box.AddComponent<LayoutElement>();
            boxLayout.minWidth = boxLayout.preferredWidth = 40f;
            boxLayout.minHeight = boxLayout.preferredHeight = 40f;
            draw(box.GetComponent<RectTransform>());
            Text label = Label(row.transform, "Key words", caption, 17, 0, Ink, TextAnchor.MiddleLeft);
            label.GetComponent<LayoutElement>().flexibleWidth = 1f;
        }

        private void HelpSpringKey(Transform parent, string caption)
        {
            HelpKeyRow(parent, "Spring key", rect => DrawEndpointIcon(rect, true, 1.35f), caption);
        }

        private void HelpGardenKey(Transform parent, string caption)
        {
            HelpKeyRow(parent, "Garden key", rect => DrawEndpointIcon(rect, false, 1.35f), caption);
        }

        private void HelpRootedKey(Transform parent, string caption)
        {
            HelpKeyRow(parent, "Rooted key", rect =>
            {
                var tile = Node("Rooted tile", rect);
                Fill(tile.GetComponent<RectTransform>());
                var body = tile.AddComponent<Image>();
                MosseloraArt.Round(body, MosseloraTheme.CardFill, 9);
                var ringNode = Node("Rooted ring", rect);
                Fill(ringNode.GetComponent<RectTransform>());
                var ringRect = ringNode.GetComponent<RectTransform>();
                ringRect.offsetMin = new Vector2(-2f, -2f);
                ringRect.offsetMax = new Vector2(2f, 2f);
                var ring = ringNode.AddComponent<Image>();
                ring.sprite = MosseloraArt.Ring(9);
                ring.type = Image.Type.Sliced;
                ring.pixelsPerUnitMultiplier = 1.1f;
                ring.color = MosseloraTheme.HintRing;
                ring.raycastTarget = false;
                var glyph = MosseloraArt.Ornament(rect, "Rooted icon", MosseloraArt.Load(MosseloraArt.IconRooted),
                    new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(24f, 24f), Vector2.zero);
                if (glyph != null) glyph.color = Ink;
            }, caption);
        }

        private void HelpOpenEndKey(Transform parent, string caption)
        {
            // The board's own open mouth: an end piece with the top port left unpartnered,
            // drawn by PipeGraphic exactly as it appears when water would spill out.
            HelpKeyRow(parent, "Open end key", rect =>
            {
                var tile = Node("Open end tile", rect);
                Fill(tile.GetComponent<RectTransform>());
                var card = tile.AddComponent<Image>();
                MosseloraArt.PaperTile(card, 9); // the same paper tile the board lays
                card.color = MosseloraTheme.TileFill(false, false, false, -1, -1, 0, 1);
                card.raycastTarget = false;
                MosseloraArt.Edge(tile.transform, MosseloraTheme.TileEdge, 9);
                var piece = Node("Piece", tile.transform);
                Fill(piece.GetComponent<RectTransform>());
                var pieceRect = piece.GetComponent<RectTransform>();
                pieceRect.offsetMin = pieceRect.offsetMax = new Vector2(4f, 4f);
                var pipe = piece.AddComponent<PipeGraphic>();
                pipe.Configure(PipeKind.End, 1, true, false, 1 << 0);
            }, caption);
        }

        private void HelpIconKey(Transform parent, string icon, string caption, Color tint)
        {
            HelpKeyRow(parent, caption + " key", rect =>
            {
                var glyph = MosseloraArt.Ornament(rect, "Key icon", MosseloraArt.Load(icon),
                    new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(30f, 30f), Vector2.zero);
                if (glyph != null) glyph.color = tint;
            }, caption);
        }

        // A small true board: the current rotations, wet tiles in water, and a honey ring on
        // every square the deduction used. It is a picture of the same board, not a diagram.
        private void HelpWhyBoard(Transform parent, Puzzle puzzle, int[] rotations, int[] points)
        {
            float cell = puzzle.Size >= 4 ? 27f : 34f;
            float gap = 3f;
            var row = Node("Why board", parent);
            var rowLayout = row.AddComponent<HorizontalLayoutGroup>();
            rowLayout.childAlignment = TextAnchor.MiddleCenter;
            rowLayout.childControlWidth = rowLayout.childControlHeight = true;
            rowLayout.childForceExpandWidth = rowLayout.childForceExpandHeight = false;
            var board = Node("Why squares", row.transform);
            var boardLayout = board.AddComponent<LayoutElement>();
            float span = puzzle.Size * cell + (puzzle.Size - 1) * gap;
            boardLayout.minWidth = boardLayout.preferredWidth = span;
            boardLayout.minHeight = boardLayout.preferredHeight = span;
            var grid = board.AddComponent<GridLayoutGroup>();
            grid.constraint = GridLayoutGroup.Constraint.FixedColumnCount;
            grid.constraintCount = puzzle.Size;
            grid.cellSize = new Vector2(cell, cell);
            grid.spacing = new Vector2(gap, gap);
            grid.childAlignment = TextAnchor.MiddleCenter;
            bool[] wet = PipeRules.Inspect(puzzle, rotations).Flowing;
            var marked = new HashSet<int>(points);
            for (int i = 0; i < puzzle.CellCount; i++)
            {
                var square = Node("Why tile " + i, board.transform);
                var body = square.AddComponent<Image>();
                MosseloraArt.Round(body, wet != null && i < wet.Length && wet[i]
                    ? MosseloraTheme.RiverWash : MosseloraTheme.CardFill, 8);
                body.raycastTarget = false;
                var pipeNode = Node("Piece", square.transform);
                Fill(pipeNode.GetComponent<RectTransform>());
                var rect = pipeNode.GetComponent<RectTransform>();
                rect.offsetMin = rect.offsetMax = new Vector2(4f, 4f);
                var pipe = pipeNode.AddComponent<PipeGraphic>();
                pipe.Configure(puzzle.Kinds[i], rotations[i], wet != null && i < wet.Length && wet[i], false, 0);
                if (!marked.Contains(i)) continue;
                var ringNode = Node("Why ring", square.transform);
                ringNode.AddComponent<LayoutElement>().ignoreLayout = true;
                var ringRect = ringNode.GetComponent<RectTransform>();
                Fill(ringRect);
                ringRect.offsetMin = new Vector2(-2f, -2f);
                ringRect.offsetMax = new Vector2(2f, 2f);
                var ring = ringNode.AddComponent<Image>();
                ring.sprite = MosseloraArt.Ring(9);
                ring.type = Image.Type.Sliced;
                ring.pixelsPerUnitMultiplier = 1.2f;
                ring.color = MosseloraTheme.HintRing;
                ring.raycastTarget = false;
            }
        }
    }
}
