Shader "Custom/WinterTreeBark"
{
    Properties
    {
        _Color ("Bark Tint", Color) = (0.72, 0.68, 0.66, 1)
        _SnowColor ("Snow / Frost Color", Color) = (0.91, 0.95, 1.0, 1)
        _MainTex ("Bark Albedo", 2D) = "white" {}
        _BumpMap ("Bark Normal", 2D) = "bump" {}
        _BumpScale ("Normal Scale", Range(0, 2)) = 1.0
        _Glossiness ("Smoothness", Range(0, 1)) = 0.14
        _SnowAmount ("Branch Top Snow", Range(0, 1)) = 0.55
        _BaseSnowHeight ("Base Snow Blend Height", Range(0, 2)) = 0.65
        _WindStrength ("Wind Sway", Range(0, 0.2)) = 0.035
        _WindSpeed ("Wind Speed", Range(0, 4)) = 0.9
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" }
        LOD 200

        CGPROGRAM
        #pragma surface surf Standard fullforwardshadows addshadow vertex:vert
        #pragma target 3.0
        #pragma multi_compile_instancing

        sampler2D _MainTex;
        sampler2D _BumpMap;
        fixed4 _Color;
        fixed4 _SnowColor;
        half _BumpScale;
        half _Glossiness;
        half _SnowAmount;
        half _BaseSnowHeight;
        float _WindStrength;
        float _WindSpeed;

        struct Input
        {
            float2 uv_MainTex;
            float2 uv_BumpMap;
            float snowMask;
            float ao;
        };

        void vert(inout appdata_full v, out Input o)
        {
            UNITY_INITIALIZE_OUTPUT(Input, o);

            float3 rootWorld = mul(unity_ObjectToWorld, float4(0, 0, 0, 1)).xyz;
            float hNorm = saturate(v.vertex.y / 12.0);
            float phase = _Time.y * _WindSpeed + rootWorld.x * 0.13 + rootWorld.z * 0.17;
            float sway = sin(phase) * _WindStrength * hNorm * hNorm * 4.0;
            v.vertex.x += sway;
            v.vertex.z += sway * 0.45;

            float3 worldNormal = UnityObjectToWorldNormal(v.normal);
            // Snow on upward-facing branches & slight frost on windward bark
            float topSnow = smoothstep(0.35, 0.85, worldNormal.y) * _SnowAmount;
            // Soft snow collar where trunk emerges from snowdrift
            float baseSnow = smoothstep(_BaseSnowHeight, 0.02, v.vertex.y) * 0.72;
            o.snowMask = saturate(max(topSnow, baseSnow));
            o.ao = lerp(0.55, 1.0, v.color.r);
        }

        void surf(Input IN, inout SurfaceOutputStandard o)
        {
            fixed4 tex = tex2D(_MainTex, IN.uv_MainTex) * _Color;
            float3 col = lerp(tex.rgb * IN.ao, _SnowColor.rgb, IN.snowMask);
            o.Albedo = col;
            o.Normal = UnpackScaleNormal(tex2D(_BumpMap, IN.uv_BumpMap), _BumpScale);
            o.Metallic = 0.0;
            o.Smoothness = lerp(_Glossiness, 0.28, IN.snowMask);
            o.Alpha = 1.0;
        }
        ENDCG
    }
    FallBack "Diffuse"
}
