Shader "Custom/PlainsFoliage"
{
    Properties
    {
        _Color ("Color Tint", Color) = (1,1,1,1)
        _MainTex ("Albedo (RGB) Alpha (A)", 2D) = "white" {}
        _BumpMap ("Normal Map", 2D) = "bump" {}
        _Cutoff ("Alpha Cutoff", Range(0,1)) = 0.4
        _Glossiness ("Smoothness", Range(0,1)) = 0.15
        _WindStrength ("Wind Strength", Range(0,0.3)) = 0.06
        _WindSpeed ("Wind Speed", Range(0,5)) = 1.6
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
        half _Glossiness;
        float _WindStrength;
        float _WindSpeed;

        struct Input
        {
            float2 uv_MainTex;
            float2 uv_BumpMap;
        };

        void vert(inout appdata_full v)
        {
            float heightFactor = saturate(v.vertex.y);
            float3 worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
            float phase = _Time.y * _WindSpeed + worldPos.x * 0.35 + worldPos.z * 0.25;
            float sway = sin(phase) * _WindStrength * heightFactor * heightFactor;
            v.vertex.x += sway;
            v.vertex.z += sway * 0.5;
        }

        void surf(Input IN, inout SurfaceOutputStandard o)
        {
            fixed4 c = tex2D(_MainTex, IN.uv_MainTex) * _Color;
            o.Albedo = c.rgb;
            o.Normal = UnpackNormal(tex2D(_BumpMap, IN.uv_BumpMap));
            o.Metallic = 0.0;
            o.Smoothness = _Glossiness;
            o.Alpha = c.a;
        }
        ENDCG
    }
    FallBack "Legacy Shaders/Transparent/Cutout/VertexLit"
}
