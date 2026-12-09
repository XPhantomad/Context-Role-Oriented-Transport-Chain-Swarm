using LinearAlgebra
using Random

# Check, if the message contains the requested information and if this is the case return the attached position
# function infoInMessage(message, text)
# 	for info in message 
# 		if info[1] == text
# 			return Position(info[2],info[3])
# 		end
# 	end
# 	return false
# end

# Check, if the message contains the requested information and in case return one or all attached position(s)
function infoInMessage(message, text, text2=" ")
	result = nothing
	for info in message 
		if info[1] == text || info[1] == text2
			# check whether a second result is closer and in case take this
			if result == nothing || (getDistance(robotSelf.position, result) > getDistance(robotSelf.position, Position(info[2],info[3])))
				result = Position(info[2],info[3])
			end
		end
	end
	if result == nothing
		return false
	end
	return result
	#length(result) >= 2 ? result : pop!(result)
end

function getDistance(pos1, pos2)
	return abs(hypot((pos1.x - pos2.x),(pos1.y-pos2.y)))
end

# get first Object of the Role in the Team
function getRoleOfTeam(team::DynamicTeam, role::Type)
	if !isempty(getObjectsOfRole(team, role))
		return getRole(getObjectsOfRole(team, role)[1], team) # TODO: eliminate magic number 1 --> getRole s OfTeam
	else
		return nothing
	end
end

# get the first Team of an given object, based on its roles
function getFirstTeam(object)
	if getRoles(object) !== nothing 
        return first(keys(getRoles(object)[nothing]))
    else
        return nothing
    end
end


function getPositionOnBaseLine(disaster::Position, radius, offset=0.0)
	global baseStation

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

# helper function for getNextPoint on arc
function rotateVector(center::Position, point::Position, angleInRadians::Real)
    fromCenterToPoint = point - center

    cosAngle = cos(angleInRadians)
    sinAngle = sin(angleInRadians)

    rotatedVector = Position(
        fromCenterToPoint.x * cosAngle - fromCenterToPoint.y * sinAngle,
        fromCenterToPoint.x * sinAngle + fromCenterToPoint.y * cosAngle,
    )

    return center + rotatedVector
end

# return positive value if point is clockwise (left) beside the connector and negative values otherwise
function sideOfLine(center::Position, point::Position)
	global baseStation
    lineDirection = baseStation - center
    fromCenterToPoint = point - center
    return lineDirection.x * fromCenterToPoint.y - lineDirection.y * fromCenterToPoint.x
end

function getPositionOnArc(disaster::Position, pointOnArc::Position, arcLength::Real, connectorTolerance::Real = 0.1 * arcLength)
	global baseStation

    # radius results from point on arc and disaster
    radius = distance(disaster, pointOnArc)
    radius == 0 && error("Current position equals the center --> no circle defined")

	# only for double checking
	baseDistance = distance(disaster, baseStation)
	baseDistance == 0 && error("Center and BaseStation are at the same point --> line not definable")

    angleStep = arcLength / radius
    angleStep > 2π && error("Arc length is larger than the whole circle")

	toBaseStation = baseStation - disaster
    connector = disaster + (radius / baseDistance) * toBaseStation

    pointOnArcIsConnector = distance(pointOnArc, connector) <= connectorTolerance

	if pointOnArcIsConnector
        # special case -> select next Observer Pos randomly on the left or roght side
        goClockwise = rand(Random.default_rng(), Bool)
    else
        goClockwise = sideOfLine(disaster, pointOnArc) < 0
    end
	rotationAngle = goClockwise ? -angleStep : angleStep
    nextPoint = rotateVector(disaster, pointOnArc, rotationAngle)


    return Position(round(nextPoint.x; digits=2), round(nextPoint.y; digits=2))
end