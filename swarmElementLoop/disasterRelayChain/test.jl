
mutable struct Position
    x::Float64
    y::Float64
end

Base.:(==)(a::Position, b::Position) = a.x == b.x && a.y == b.y

# Arithmetik für Position
Base.:-(a::Position, b::Position) = Position(a.x - b.x, a.y - b.y)
Base.:+(a::Position, b::Position) = Position(a.x + b.x, a.y + b.y)
Base.:*(s::Real, a::Position)     = Position(s * a.x, s * a.y)
Base.:*(a::Position, s::Real)     = s * a

# Länge (Betrag) und Abstand
using LinearAlgebra
LinearAlgebra.norm(a::Position) = hypot(a.x, a.y)
distance(a::Position, b::Position) = norm(a - b)

"""
    connector_point(disaster, base, radius) -> Position

Punkt auf der Strecke disaster→base mit Abstand `radius` zu `disaster`.
Liegt `base` näher als `radius`, wird `base` zurückgegeben.
"""
function getPositionOnBaseLine(disaster::Position, radius, offset=0.0)
	baseStation = Position(-1, 1.2)

	vecDisasterBase = baseStation - disaster
	dist = hypot(vecDisasterBase.x, vecDisasterBase.y)
	#print(dist)

    dist == 0 && error("Disaster and BaseStation are at the same point --> direction not definable")

    # Radius is larger than the distance between disastern and base station -> take base station
    radius >= dist && return baseStation

	right = Position(vecDisasterBase.y, -vecDisasterBase.x) # additional offset for the inverse direction (Base -> Disaster) if chain complete
    resultingPos = disaster + (1 / dist) * (radius * vecDisasterBase + offset * right)
    return Position(round(resultingPos.x; digits=2), round(resultingPos.y; digits=2))
end

# Test
D = Position(3.0, 5.0)
B = Position(1, 1)
C = getPositionOnBaseLine(B, -0.7, 0.4)

println(C)                  # Position(2.683…, 1.341…)
println(distance(C, D))     # ≈ 3.0
println(hypot(C.x, C.y))


