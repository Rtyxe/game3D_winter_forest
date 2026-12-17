Shader "Custom/WinterFoliage"
{
    Properties
    {
        _Color ("Winter Tint", Color) = (0.86, 0.88, 0.92, 1)
        _SnowColor ("Frost / Snow Color", Color) = (0.90, 0.94, 0.99, 1)
        _MainTex ("Albedo (RGB) Alpha (A)", 2D) = "white" {}
        _BumpMap ("Normal Map", 2D) = "bump" {}
        _Cutoff ("Alpha Cutoff", Range(0,1)) = 0.36
        _Desaturate ("Desaturation", Range(0,1)) = 0.55
        _FrostAmount ("Frost / Snow Amount", Range(0,1)) = 0.48
        _Glossiness ("Smoothness", Range(0,1)) = 0.18
        _WindStrength ("Wind Strength", Range(0,0.3)) = 0.04
        _WindSpeed ("Wind Speed", Range(0,5)) = 1.4
    }
    SubShader
    {
        Tags { "Queue"="AlphaTest" "RenderType"="TransparentCutout" "IgnoreProjector"="True" }
        LOD 200
        Cull Off

        CGPROGRAM
        #pragma surface surf Standard alphatest:_Cutoff addshadow fullforwardshadows vertex:vert
        #pragma target 3.0
        #pragma multi_compile_instancing

        sampler2D _MainTex;
        sampler2D _BumpMap;
        fixed4 _Color;
        fixed4 _SnowColor;
        half _Desaturate;
        half _FrostAmount;
        half _Glossiness;
        float _WindStrength;
        float _WindSpeed;

        struct Input
        {
            float2 uv_MainTex;
            float2 uv_BumpMap;
            float frostMask;
        };

        void vert(inout appdata_full v, out Input o)
        {
            UNITY_INITIALIZE_OUTPUT(Input, o);
            float heightFactor = saturate(v.vertex.y);
            float3 worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
            float phase = _Time.y * _WindSpeed + worldPos.x * 0.35 + worldPos.z * 0.25;
            float sway = sin(phase) * _WindStrength * heightFactor * heightFactor;
            v.vertex.x += sway;
            v.vertex.z += sway * 0.5;

            float3 worldNormal = UnityObjectToWorldNormal(v.normal);
            float upFactor = saturate(worldNormal.y * 0.5 + 0.5);
            // More frost on top tips and upward-facing leaves/twigs, plus subtle base snow blend
            float tipFrost = saturate(heightFactor * 0.75 + upFactor * 0.45);
            float baseSnow = saturate(1.0 - heightFactor * 5.0) * 0.55;
            o.frostMask = saturate(max(tipFrost * _FrostAmount, baseSnow));
        }

        void surf(Input IN, inout SurfaceOutputStandard o)
        {
            fixed4 tex = tex2D(_MainTex, IN.uv_MainTex);
            float lum = dot(tex.rgb, float3(0.299, 0.587, 0.114));
            float3 winterBase = lerp(tex.rgb, float3(lum, lum, lum), _Desaturate) * _Color.rgb;
            float3 finalCol = lerp(winterBase, _SnowColor.rgb, IN.frostMask);

            o.Albedo = finalCol;
            o.Normal = UnpackNormal(tex2D(_BumpMap, IN.uv_BumpMap));
            o.Metallic = 0.0;
            o.Smoothness = lerp(_Glossiness, 0.32, IN.frostMask);
            o.Alpha = tex.a;
        }
        ENDCG
    }
    FallBack "Legacy Shaders/Transparent/Cutout/VertexLit"
}
