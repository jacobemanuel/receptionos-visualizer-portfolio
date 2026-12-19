if (_ClipEnabled > 0.5 && length(_ClippingPlaneNorm.xyz) > 0.1)
{
    float3 rel = input.positionWS - _ClippingPlanePos.xyz;
    float2 card = float2(dot(rel, _ClippingPlaneRight.xyz), dot(rel, _ClippingPlaneUp.xyz));
    float insideCard = step(abs(card.x), _ClippingPlaneHalfSize.x) * step(abs(card.y), _ClippingPlaneHalfSize.y);
    float dist = dot(rel, _ClippingPlaneNorm.xyz);
    if (insideCard > 0.5)
    {
        clip(dist); // If dist < 0 inside the card, pixel is discarded.
    }
}
