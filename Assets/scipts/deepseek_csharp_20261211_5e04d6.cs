using UnityEngine;

public class CenterAsterisk : MonoBehaviour
{
    public int fontSize = 40;
    public Color textColor = Color.white;

    void OnGUI()
    {
        GUIStyle style = new GUIStyle();
        style.fontSize = fontSize;
        style.normal.textColor = textColor;
        style.alignment = TextAnchor.MiddleCenter;

        GUI.Label(new Rect(0, 0, Screen.width, Screen.height), "*", style);
    }
}