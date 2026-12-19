using System;
using System.Collections;
using System.Globalization;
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

        // The one back gesture: Android back or the keyboard's Escape closes the topmost open
        // layer, and only that one. Each layer keeps its own close method; this picks which.
        // Top to bottom: the letter, the family sheet, the sheets (seed book, stall, name,
        // dates, deeper boards, travel, river map), the menu, the journal, the choice preview, the puzzle card.
        private void HandleBackGesture()
        {
            if (!BackKeyPressed()) return;
            if (helpSheet != null) CloseHelp(); // I438: the help page sits above everything it explains
            else if (handSheet != null) DeclineHand();
            else if (letterCard != null) CloseLetter();
            else if (familySheet != null) familySheet.Close();
            else if (seedBookSheet != null) CloseSeedBook();
            else if (marketSheet != null) CloseMarketSheet();
            else if (nameSheet != null) CloseNameSheet();
            else if (datesSheet != null) CloseDatesSheet();
            else if (weeklySheet != null) CloseWeeklyBoardSheet();
            else if (travelSheet != null) CloseTravelSheet(); // v1 #43
            else if (riverMapSheet != null) CloseRiverMap(); // checklist 45
            else if (menuOpen) SetMenu(false);
            else if (showJournal) CloseJournal();
            else if (choicePreview != null) CloseChoicePreview();
            else if (openCard != null) openCard.Close();
        }

        // Android back and a keyboard's Escape arrive as the same key press.
        private static bool BackKeyPressed()
        {
#if !ENABLE_LEGACY_INPUT_MANAGER && ENABLE_INPUT_SYSTEM
            var keyboard = UnityEngine.InputSystem.Keyboard.current;
            return keyboard != null && keyboard.escapeKey.wasPressedThisFrame;
#elif ENABLE_LEGACY_INPUT_MANAGER
            return Input.GetKeyDown(KeyCode.Escape);
#else
            return false;
#endif
        }

        // Shuts the journal and forgets its page and tab. The close button and the veil both use it.
        internal void CloseJournal()
        {
            showJournal = false;
            journalOpenPage = -1;
            almanacTab = false;
            familyTab = false;
            waysTab = false;
            Rebuild();
        }

        // The one back control's placement (BackPlacement): its top corner, inset and size.
        // Shared by every sheet, card and panel that has a close or back control.
        internal static void PlaceBack(RectTransform control)
        {
            bool right = BackPlacement.Corner == BackCorner.TopRight;
            control.anchorMin = control.anchorMax = control.pivot = new Vector2(right ? 1f : 0f, 1f);
            control.anchoredPosition = new Vector2(right ? -BackPlacement.Inset : BackPlacement.Inset, -BackPlacement.Inset);
            control.sizeDelta = new Vector2(BackPlacement.Size, BackPlacement.Size);
            var layout = control.GetComponent<LayoutElement>();
            if (layout == null) layout = control.gameObject.AddComponent<LayoutElement>();
            layout.ignoreLayout = true;
            layout.minWidth = layout.preferredWidth = layout.minHeight = layout.preferredHeight = BackPlacement.Size;
        }

        private void SetMenu(bool open)
        {
            menuOpen = open;
            if (!open) postcardCopied = false;
            if (open) speakingWith = -1;
            Rebuild();
            if (open && menuScroll != null) menuScroll.verticalNormalizedPosition = 1f;
        }

        // Top of the sheet: a close button, then every setting as one icon row.
        private void MenuHeader(bool offerLanguage)
        {
            SheetClose(menuContent, "Close menu", () => SetMenu(false));
            // Shown only when there is a stream in progress to reset (I109).
            if (!world.Completed && !world.Solved && !showingMemory && world.CanUndo)
            {
                Transform row = CenteredRow("Restart stream row");
                Button restart = IconButton(row, "Restart", GameLocalization.Text("restart"),
                    MosseloraArt.IconRestart, () => { Act(() => world.Restart(), "restart"); SetMenu(false); },
                    78, MosseloraTheme.QuietAction, false, null, true);
                Width(restart, 200);
            }
            SettingsRow(offerLanguage);
        }

        // Floating game chrome: a leaf menu button (left, with a new-memory dot) and the
        // memory book (right). Rebuilt with the page so state stays honest.
        private void BuildChrome(bool living)
        {
            if (chrome == null) return;
            CloseFan();
            // One corner button (I191): book, almanac, postcard, home and settings
            // open from it as a fan of round tokens, instead of a button per corner.
            Button menu = IconButton(chrome, "Open menu", GameLocalization.Text("menu"),
                MosseloraArt.IconMenu, () => {
                    if (menuOpen) SetMenu(false);
                    else if (showJournal) { showJournal = false; journalOpenPage = -1; almanacTab = false; familyTab = false; waysTab = false; Rebuild(); }
                    else ToggleFan(false);
                }, 54, menuOpen || showJournal ? MosseloraTheme.ForestAction : MosseloraTheme.QuietAction);
            PlaceChrome(menu, MenuCornerAnchor, new Vector2(MenuSideOffset, MenuInset)); // checklist 94 and 5: bottom corner for the hand
            if (living && world.Choices.Length > 0 && !showJournal) MarkUnreadMemory(menu, MenuSeenKey);
            // I438: the same "?" in the same top corner of every play screen.
            HelpToken(chrome, false, OpenHelp);
        }

        // ---- Checklist 94: the menu button sits in the bottom-left corner, inside the safe area, within one
        // thumb's reach in both orientations (founder decision 2026-11-28). Bottom controls keep MenuReserve
        // clear on their left so the two never overlap.
        internal const float MenuInset = 14f, MenuSize = 54f;
        internal const float MenuReserve = MenuInset + MenuSize + 12f;

        // ---- I191: the fan menu. One corner button opens a column of round
        // tokens over it; a tap anywhere else folds it away again.
        private GameObject fan;
        private const float FanCell = 64f, FanGap = 12f, FanFootMargin = 12f; // a fan token, the gap, room at the top

        private void CloseFan()
        {
            if (fan == null) return;
            fan.SetActive(false);
            Destroy(fan);
            fan = null;
            semanticsDirty = true;
        }

        // Removes the dot from the menu button itself (its child "Has a new memory"); the
        // book token inside the fan has its own dot and is not touched.
        private void ClearMenuDot()
        {
            if (canvasRoot == null) return;
            foreach (Transform t in canvasRoot.GetComponentsInChildren<Transform>(true))
                if (t.name == "Has a new memory" && t.parent != null && t.parent.name == "Open menu")
                    Destroy(t.gameObject);
        }

        private void ToggleFan(bool fromHub)
        {
            if (fan != null) { CloseFan(); return; }
            if (canvasRoot == null) return;
            // Opening the menu reads its dot (B1b): the dot on the menu button goes now and stays
            // gone. The book inside the fan keeps its own dot until the book is opened.
            if (world.Mode == PlayMode.Living && world.Choices.Length > 0)
            {
                PlayerPrefs.SetInt(MenuSeenKey, world.Choices.Length);
                PlayerPrefs.Save();
                ClearMenuDot();
            }
            speakingWith = -1;
            fan = Node("Menu fan", canvasRoot);
            Fill(fan.GetComponent<RectTransform>());
            var scrim = fan.AddComponent<Image>();
            scrim.color = new Color(0.08f, 0.14f, 0.11f, 0.30f);
            var away = fan.AddComponent<Button>();
            away.transition = Selectable.Transition.None;
            away.onClick.AddListener(CloseFan);
            var column = Node("Fan column", fan.transform);
            var columnRect = column.GetComponent<RectTransform>();
            Rect safe = Screen.safeArea;
            float w = Mathf.Max(1, Screen.width), h = Mathf.Max(1, Screen.height);
            // Checklist 5: a right hand's menu sits bottom-right, so the fan hangs from that side instead.
            bool onRight = MenuOnRight;
            columnRect.anchorMin = columnRect.anchorMax = new Vector2((onRight ? safe.xMax : safe.xMin) / w, safe.yMin / h);
            columnRect.pivot = new Vector2(onRight ? 1f : 0f, 0f);
            // Checklist 94: the fan opens upward from the bottom-left menu button. Its bottom-left corner sits
            // just above the button (set below, once the button's place is known), so the token used last is
            // first, nearest the thumb, and the rest climb toward the top of the screen.
            // Checklist 11: the fan holds more tokens now (letters, basket, seed book), so it fills upward and
            // wraps into a second column when the screen is too short (landscape): every token stays on
            // screen, and the one used last is still first, right over the corner button.
            var stack = column.AddComponent<GridLayoutGroup>();
            stack.cellSize = new Vector2(FanCell, FanCell);
            stack.spacing = new Vector2(FanGap, FanGap);
            stack.startCorner = onRight ? GridLayoutGroup.Corner.LowerRight : GridLayoutGroup.Corner.LowerLeft;
            stack.startAxis = GridLayoutGroup.Axis.Vertical;
            stack.childAlignment = onRight ? TextAnchor.LowerRight : TextAnchor.LowerLeft;
            stack.constraint = GridLayoutGroup.Constraint.FixedRowCount;
            stack.constraintCount = 99; // set below, once the fan hangs from the corner button
            var fit = column.AddComponent<ContentSizeFitter>();
            fit.horizontalFit = ContentSizeFitter.FitMode.PreferredSize;
            fit.verticalFit = ContentSizeFitter.FitMode.PreferredSize;
            bool living = world.Mode == PlayMode.Living;
            bool memories = living && world.Choices.Length > 0;
            var tokens = new System.Collections.Generic.List<GameObject>();
            if (!fromHub && titleScreen == null)
                tokens.Add(FanToken(column.transform, "Home", "Home", MosseloraArt.IconHome, () => {
                    CloseFan();
                    menuOpen = false;
                    showJournal = false;
                    BuildTitleScreen(canvasRoot);
                }));
            if (memories)
            {
                GameObject book = FanToken(column.transform, "Memories", GameLocalization.Text("journal_show"),
                    MosseloraArt.IconJournal, () => OpenBook(false));
                MarkUnreadMemory(book.GetComponent<Button>());
                tokens.Add(book);
                GameObject almanac = FanToken(column.transform, "Almanac", "Almanac", MosseloraArt.IconJournal,
                    () => OpenBook(true));
                // A painted sapling, not a second book (as on the book's tab).
                Transform glyph = almanac.transform.Find("Icon");
                Sprite sapling = MosseloraArt.Load(GardenCatalog.Get(VillageChoice.ShadeTree, 0).Art);
                Image glyphImage = glyph != null ? glyph.GetComponent<Image>() : null;
                if (glyphImage != null && sapling != null) { glyphImage.sprite = sapling; glyphImage.color = Color.white; }
                tokens.Add(almanac);
            }
            if (living && FamilyShown())
                tokens.Add(FanToken(column.transform, "Family", "Family", MosseloraArt.IconNeighbors, () => {
                    CloseFan();
                    OpenFamily();
                }));
            if (living && titleScreen != null)
            {
                // I294 (idea 50, ma): just look. Everything but the garden steps aside.
                GameObject look = FanToken(column.transform, "Just look at the garden", "Look", MosseloraArt.IconSun,
                    () => { CloseFan(); EnterQuiet(); });
                Transform lookGlyph = look.transform.Find("Icon");
                Image lookImage = lookGlyph != null ? lookGlyph.GetComponent<Image>() : null;
                // I346 (run 3, P4): a tiny painting of the garden says "look", where a sprig didn't.
                Sprite view = MosseloraArt.Load(MosseloraArt.VignetteTree) ?? MosseloraArt.Load(MosseloraArt.Sprig);
                if (lookImage != null && view != null)
                {
                    lookImage.sprite = view;
                    lookImage.color = Color.white;
                    lookImage.preserveAspect = true;
                    ((RectTransform)lookGlyph).sizeDelta = new Vector2(48f, 40f);
                }
                tokens.Add(look);
            }
            // Checklist 11: the letterbox, the basket and the seed book moved here from home, so home keeps
            // only the menu button and the play token. Each opens its own place and closes the fan.
            if (living && titleScreen != null && world.Letters.Length > 0)
            {
                GameObject letters = FanToken(column.transform, "Letters", "Letters", "letterbox", () => {
                    CloseFan();
                    ShowLetter(0);
                });
                // The painted letterbox keeps its own colours (a glyph's ink would make it a silhouette).
                Transform letterGlyph = letters.transform.Find("Icon");
                Image letterImage = letterGlyph != null ? letterGlyph.GetComponent<Image>() : null;
                if (letterImage != null) { letterImage.color = Color.white; letterImage.preserveAspect = true; }
                // An unread letter shows its sealed envelope on the token (the menu button wears a dot).
                if (UnreadLetterCount() > 0)
                    MosseloraArt.Ornament(letters.transform, "Unread letter", MosseloraArt.Load("letter-sealed"),
                        new Vector2(1f, 1f), new Vector2(0.5f, 0.5f), new Vector2(30f, 24f), new Vector2(-2f, -2f));
                tokens.Add(letters);
            }
            if (memories && titleScreen != null)
            {
                GameObject basket = FanToken(column.transform, "Basket", "Basket", "food-basket", () => {
                    CloseFan();
                    basketOpen = true; // the tray opens as the old basket toggle opened it
                    basketKind = world.Choices.Length - 1;
                    RefreshMaps();
                });
                BasketFanCue(basket.GetComponent<Button>());
                tokens.Add(basket);
                tokens.Add(FanToken(column.transform, "Seed book", "Seed book", TreePlay.SeedIcon, () => {
                    CloseFan();
                    OpenSeedBook(); // the seed book the purse used to open
                }));
            }
            tokens.Add(FanToken(column.transform, "Settings", GameLocalization.Text("menu"), MosseloraArt.IconSettings,
                () => { CloseFan(); CloseTitle(); SetMenu(true); }));
            tokens = ArrangeFan(tokens); // checklist 15: the token used last opens first, nearest the thumb
            // Hang the fan just above the corner button it came from: the column's bottom-left sits one gap
            // above the button's top-left corner (GetWorldCorners: 0 bottom-left, 1 top-left).
            // With home open, its own corner button (the page's chrome button sits behind home, and may not
            // have been rebuilt since the hand changed); otherwise the page's.
            Transform cornerHost = titleScreen != null ? titleScreen.transform : (Transform)canvasRoot;
            Button[] cornerButtons = cornerHost.GetComponentsInChildren<Button>();
            if (System.Array.Find(cornerButtons, b => b.name == "Open menu" && b.gameObject.activeInHierarchy) == null)
                cornerButtons = canvasRoot.GetComponentsInChildren<Button>();
            foreach (Button corner in cornerButtons)
                if (corner.name == "Open menu" && corner.gameObject.activeInHierarchy)
                {
                    var corners = new Vector3[4];
                    ((RectTransform)corner.transform).GetWorldCorners(corners);
                    columnRect.position = corners[onRight ? 2 : 1] + new Vector3(0f, 12f * canvasRoot.lossyScale.y, 0f);
                    break;
                }
            // How many tokens fit up from here: below the top of the safe area, and no higher than the one-thumb
            // band (checklist 94: a third of the screen in portrait, a quarter in landscape). A longer fan wraps
            // into another column rather than climbing out of reach.
            var screenCorners = new Vector3[4];
            canvasRoot.GetWorldCorners(screenCorners);
            float headMargin = (Mathf.Max(0f, Screen.height - safe.yMax) / h) * canvasRoot.rect.height + FanFootMargin;
            float fromFoot = (screenCorners[1].y - columnRect.position.y) / Mathf.Max(0.0001f, canvasRoot.lossyScale.y);
            bool portrait = canvasRoot.rect.height > canvasRoot.rect.width;
            float reachTop = ThumbReach.TopOfReach(canvasRoot.rect.height, portrait);
            float room = Mathf.Min(fromFoot - headMargin, fromFoot - reachTop);
            stack.constraintCount = FanOrder.RowsThatFit(room, FanCell, FanGap, tokens.Count);
            if (gentleMotion)
                for (int i = 0; i < tokens.Count; i++) StartCoroutine(FanIn(tokens[i], i * 0.045f));
            semanticsDirty = true;
        }

        // ---- I294: quiet mode. Home's controls, words and purse step aside; only the garden
        // stays, with its light, neighbours and seasons. A tap anywhere brings it all back.
        private readonly System.Collections.Generic.List<GameObject> quieted = new System.Collections.Generic.List<GameObject>();
        private GameObject quietLayer;

        internal bool Quiet { get { return quietLayer != null; } }

        internal void EnterQuiet() { EnterQuiet(false); }

        internal void EnterQuiet(bool wholeRiver)
        {
            if (titleScreen == null || quietLayer != null) return;
            if (wholeRiver && hubMapView != null) hubMapView.LookOut(true); // I319
            quieted.Clear();
            // Keep only the line of parents that holds home's live map; every sibling along
            // that line steps aside (b305: in portrait, controls also lived outside the title).
            Transform keep = hubMapView != null ? hubMapView.transform : titleScreen.transform.Find("Village window");
            Transform stop = canvasRoot != null ? canvasRoot.parent : null;
            for (Transform at = keep; at != null && at.parent != null && at != stop; at = at.parent)
            {
                foreach (Transform sibling in at.parent)
                    if (sibling != at && sibling.gameObject.activeSelf && sibling.GetComponent<Canvas>() == null &&
                        sibling.GetComponent<UnityEngine.EventSystems.EventSystem>() == null)
                    {
                        quieted.Add(sibling.gameObject);
                        sibling.gameObject.SetActive(false);
                    }
                if (at == (Transform)canvasRoot) break;
            }
#if UNITY_EDITOR || DEVELOPMENT_BUILD
            var hidNames = new System.Collections.Generic.List<string>();
            foreach (GameObject hid in quieted) hidNames.Add(hid.name);
            Debug.Log("MOSSELORA_QUIET hid " + quieted.Count + " under " + titleScreen.name + " (" +
                titleScreen.transform.childCount + " children): " + string.Join(", ", hidNames));
#endif
            quietLayer = Node("Quiet garden. Tap anywhere to come back.", canvasRoot != null ? (Transform)canvasRoot : titleScreen.transform);
            quietLayer.transform.SetAsLastSibling();
            Fill(quietLayer.GetComponent<RectTransform>());
            var catcher = quietLayer.AddComponent<Image>();
            catcher.color = new Color(0f, 0f, 0f, 0f); // invisible, still takes the tap
            var back = quietLayer.AddComponent<Button>();
            back.transition = Selectable.Transition.None;
            back.onClick.AddListener(ExitQuiet);
            // A small sprig in the corner says how to come back, then fades away.
            Sprite sprig = MosseloraArt.Load(MosseloraArt.Sprig);
            if (sprig != null)
            {
                var cue = MosseloraArt.Ornament(quietLayer.transform, "Tap to come back", sprig, new Vector2(1f, 0f),
                    new Vector2(1f, 0f), new Vector2(44f, 44f), new Vector2(-28f, 40f));
                if (cue != null) cue.gameObject.AddComponent<CueFade>().After = gentleMotion ? 2.5f : 4f;
            }
            semanticsDirty = true;
        }

        internal void ExitQuiet()
        {
            if (hubMapView != null) hubMapView.LookOut(false);
            if (quietLayer != null) Destroy(quietLayer);
            quietLayer = null;
            foreach (GameObject hidden in quieted)
                if (hidden != null) hidden.SetActive(true);
            quieted.Clear();
            semanticsDirty = true;
        }
    }
}
