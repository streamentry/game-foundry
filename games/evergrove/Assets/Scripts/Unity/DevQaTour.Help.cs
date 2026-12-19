#if UNITY_EDITOR || DEVELOPMENT_BUILD
using System.Collections;
using UnityEngine;

namespace Evergrove.UnityClient
{
    /// <summary>
    /// I438 tour: the live hint behind the help page, the page from its top and foot, and the
    /// same board again after one tap on close. Split from DevQaTour.cs so the main tour keeps
    /// its size budget; the steps run at the exact place a first-time player first needs them.
    /// </summary>
    public sealed partial class DevQaTour
    {
        private IEnumerator HelpShots()
        {
            app.QaHint();
            for (int f = 0; f < 4; f++) yield return null;
            yield return new WaitForEndOfFrame();
            SavePng("01b-guide-clue.png");

            app.QaOpenHelp();
            for (int f = 0; f < 6; f++) yield return null;
            yield return new WaitForEndOfFrame();
            SavePng("01c-help.png");

            app.QaHelpToBottom();
            for (int f = 0; f < 4; f++) yield return null;
            yield return new WaitForEndOfFrame();
            SavePng("01d-help-why.png");

            app.QaCloseHelp();
            for (int f = 0; f < 4; f++) yield return null;
            yield return new WaitForEndOfFrame();
            SavePng("01e-help-closed.png");
        }
    }
}
#endif
