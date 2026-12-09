using Random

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

# Abstand zweier Positionen
function distance_between(a::Position, b::Position)
    difference = a - b
    return hypot(difference.x, difference.y)
end

# Dreht einen Punkt um einen Mittelpunkt (angleInRadians > 0: gegen den Uhrzeigersinn)
function rotate_around(center::Position, point::Position, angleInRadians::Real)
    fromCenterToPoint = point - center

    cosAngle = cos(angleInRadians)
    sinAngle = sin(angleInRadians)

    rotatedVector = Position(
        fromCenterToPoint.x * cosAngle - fromCenterToPoint.y * sinAngle,
        fromCenterToPoint.x * sinAngle + fromCenterToPoint.y * cosAngle,
    )

    return center + rotatedVector
end

# Auf welcher Seite der Linie center -> baseStation liegt `point`?
#   > 0: links,  < 0: rechts,  == 0: genau auf der Linie
function side_of_line(center::Position, baseStation::Position, point::Position)
    lineDirection = baseStation - center
    fromCenterToPoint = point - center
    return lineDirection.x * fromCenterToPoint.y - lineDirection.y * fromCenterToPoint.x
end



"""
    next_point_on_arc(center, pointOnArc, baseStation, arcLength; connectorTolerance) -> Position

Nächster Punkt auf dem Kreis um `center` (Disaster) im Abstand `arcLength` (Bogenlänge) von `pointOnArc`.

Der Connector ist der feste Punkt auf der Linie center -> baseStation im Abstand `radius` vom Zentrum.

Richtung:
- `pointOnArc` nahe am Connector:   immer im Uhrzeigersinn
- `pointOnArc` links vom Connector: im Uhrzeigersinn
- `pointOnArc` rechts vom Connector: gegen den Uhrzeigersinn
"""
function next_point_on_arc(center::Position, pointOnArc::Position,
                           baseStation::Position, arcLength::Real;
                           connectorTolerance::Real = 0.1 * arcLength,
                           rng::AbstractRNG = Random.default_rng())

    # Radius ergibt sich aus dem Punkt auf dem Bogen
    radius = distance_between(center, pointOnArc)
    radius == 0 && error("Point on arc equals the center --> no circle defined")

    baseDistance = distance_between(center, baseStation)
    baseDistance == 0 && error("Center and BaseStation are at the same point --> line not definable")

    # Bogenlänge = Radius * Winkel  =>  Winkel = Bogenlänge / Radius
    angleStep = arcLength / radius
    angleStep > 2π && error("Arc length is larger than the whole circle")

    # Connector: Punkt auf der Linie center -> baseStation im Abstand `radius`
    toBaseStation = baseStation - center
    connector = center + (radius / baseDistance) * toBaseStation

    isConnector = distance_between(pointOnArc, connector) <= connectorTolerance

    if isConnector
        # Spezialfall: Der Connector selbst ist der Ausgangspunkt -> Richtung zufällig
        goClockwise = rand(rng, Bool)
    else
        # side_of_line < 0: Punkt liegt auf der Uhrzeigerseite des Connectors
        # side_of_line > 0: Punkt liegt auf der Gegenuhrzeigerseite des Connectors
        # In beiden Fällen geht es in dieser Richtung weiter, also vom Connector weg.
        goClockwise = side_of_line(center, baseStation, pointOnArc) < 0
    end

    rotationAngle = goClockwise ? -angleStep : angleStep
    nextPoint = rotate_around(center, pointOnArc, rotationAngle)

    return Position(round(nextPoint.x; digits=2), round(nextPoint.y; digits=2))
end

disaster    = Position(5.0, 1.0)
baseStation = Position(0.0, 1.0)        # Connector liegt bei (0.7, 0.0)

# am Connector: Uhrzeigersinn
observerCW = next_point_on_arc(disaster, Position(4.3, 1.0), baseStation, 0.55)   # ≈ (0.49, -0.5)
println(observerCW)

# links vom Connector (oberhalb der Linie): Uhrzeigersinn
observerCW2nd = next_point_on_arc(disaster, observerCW, baseStation, 0.55)   # ≈ (0.5, 0.49)
println(observerCW2nd)

# rechts vom Connector (unterhalb der Linie): gegen den Uhrzeigersinn
observerCW = next_point_on_arc(disaster, Position(4.3, 1.0), baseStation, 0.55)   # ≈ (0.49, -0.5)
println(observerCW)

# links vom Connector (oberhalb der Linie): Uhrzeigersinn
observerCW2nd = next_point_on_arc(disaster, observerCW, baseStation, 0.55)   # ≈ (0.5, 0.49)
println(observerCW2nd)

observerCW = next_point_on_arc(disaster, Position(4.3, 1.0), baseStation, 0.55)   # ≈ (0.49, -0.5)
println(observerCW)

# links vom Connector (oberhalb der Linie): Uhrzeigersinn
observerCW2nd = next_point_on_arc(disaster, observerCW, baseStation, 0.55)   # ≈ (0.5, 0.49)
println(observerCW2nd)