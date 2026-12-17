Shader "Custom/WinterTreeNeedles"
{
    Properties
    {
        _Color ("Needle Tint", Color) = (0.85, 0.92, 0.88, 1)
        _SnowColor ("Snow Color", Color) = (0.92, 0.95, 1.0, 1)
        _MainTex ("Bough Albedo (RGB) Alpha (A)", 2D) = "white" {}
        _BumpMap ("Bough Normal", 2D) = "bump" {}
        _Cutoff ("Alpha Cutoff", Range(0, 1)) = 0.38
        _SnowAmount ("Snow Coverage", Range(0, 1)) = 0.78
        _SnowThreshold ("Snow Slope Threshold", Range(-0.5, 0.9)) = 0.12
        _Glossiness ("Needle Smoothness", Range(0, 1)) = 0.16
        _WindStrength ("Wind Sway", Range(0, 0.2)) = 0.035
        _WindSpeed ("Wind Speed", Range(0, 4)) = 0.9
    }
    SubShader
    {
        Tags { "Queue"="AlphaTest" "RenderType"="TransparentCutout" "IgnoreProjector"="True" }
        LOD 200
        Cull Off

        CGPROGRAM
        #pragma surface surf Standard alphatest:_Cutoff fullforwardshadows addshadow vertex:vert
        #pragma target 3.0
        #pragma multi_compile_instancing

        sampler2D _MainTex;
        sampler2D _BumpMap;
        fixed4 _Color;
        fixed4 _SnowColor;
        half _SnowAmount;
        half _SnowThreshold;
        half _Glossiness;
        float _WindStrength;
        float _WindSpeed;

        struct Input
        {
            float2 uv_MainTex;
            float2 uv_BumpMap;
            float ao;
            float snowFactor;
            float3 worldPos;
            fixed facing : VFACE;
        };

        void vert(inout appdata_full v, out Input o)
        {
            UNITY_INITIALIZE_OUTPUT(Input, o);

            float3 rootWorld = mul(unity_ObjectToWorld, float4(0, 0, 0, 1)).xyz;
            float3 vertWorld = mul(unity_ObjectToWorld, v.vertex).xyz;

            // Primary tree sway matching trunk
            float hNorm = saturate(v.vertex.y / 12.0);
            float phase = _Time.y * _WindSpeed + rootWorld.x * 0.13 + rootWorld.z * 0.17;
            float sway = sin(phase) * _WindStrength * hNorm * hNorm * 4.0;

            // Secondary gentle bough-tip flutter
            float flutter = sin(_Time.y * 2.1 + vertWorld.x * 0.8 + vertWorld.z * 0.8) * 0.025 * v.color.b;
            v.vertex.x += sway + flutter;
            v.vertex.z += sway * 0.45 + flutter * 0.6;
            v.vertex.y += flutter * 0.25;

            float3 wn = UnityObjectToWorldNormal(v.normal);
            // Vertex color: R = interior-to-tip AO, G = upper bough snow catch, B = tip sway weight
            o.ao = lerp(0.32, 1.0, v.color.r);
            float upMask = smoothstep(_SnowThreshold, _SnowThreshold + 0.55, wn.y);
            o.snowFactor = saturate(upMask * v.color.g * _SnowAmount);
        }

        void surf(Input IN, inout SurfaceOutputStandard o)
        {
            fixed4 tex = tex2D(_MainTex, IN.uv_MainTex);

            // Organic spatial breakup so snow forms soft natural patches/pillows on boughs
            float breakup = sin(IN.worldPos.x * 1.9 + IN.worldPos.z * 1.3) * 0.12
                          + cos(IN.worldPos.x * 3.7 - IN.worldPos.z * 2.9) * 0.08;
            float topFace = IN.facing > 0 ? 1.0 : 0.06;
            float snow = smoothstep(0.18, 0.72, IN.snowFactor + breakup + (tex.g - 0.22) * 0.25) * topFace;

            // Rich deep-forest evergreen needles in shadow, crisp sunlit snow on top!
            float3 needleCol = tex.rgb * _Color.rgb * IN.ao * (IN.facing > 0 ? 1.0 : 0.72);
            // Slightly brighten snow with AO so deep inner snow has cool soft shadow
            float3 snowCol = _SnowColor.rgb * lerp(0.76, 1.0, IN.ao);

            o.Albedo = lerp(needleCol, snowCol, snow);
            float3 n = UnpackNormal(tex2D(_BumpMap, IN.uv_BumpMap));
            if (IN.facing < 0) n.z = -n.z;
            o.Normal = n;
            o.Metallic = 0.0;
            o.Smoothness = lerp(_Glossiness, 0.28, snow);
            o.Alpha = tex.a;
        }
        ENDCG
    }
    FallBack "Legacy Shaders/Transparent/Cutout/VertexLit"
}
