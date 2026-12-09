include("../src/Contexts.jl")
using .Contexts
using LinearAlgebra


abstract type AbstractRobot end

mutable struct Position
	x:: Float64
	y:: Float64
end

Base.:(==)(a::Position, b::Position) = a.x == b.x && a.y == b.y
# Arithmetic for Positions
Base.:-(a::Position, b::Position) = Position(a.x - b.x, a.y - b.y)
Base.:+(a::Position, b::Position) = Position(a.x + b.x, a.y + b.y)
Base.:*(s::Real, a::Position)     = Position(s * a.x, s * a.y)
Base.:*(a::Position, s::Real)     = s * a

# Length and Distance
LinearAlgebra.norm(a::Position) = hypot(a.x, a.y)
distance(a::Position, b::Position) = norm(a - b)

mutable struct Robot <: AbstractRobot
	name::String
	goalReached::Bool
	position::Position
	waiting::Bool
	goalGiven::Bool
	proximity::Bool
end

mutable struct PerceivedRobot <: AbstractRobot
	name::String
	position::Position

end


mutable struct DatafromSRL
	x::Float64
	y::Float64
	load::Bool
	goalReached::Bool
	proximity::Bool
end

abstract type RelayChainMemberType <: Role end


@newDynamicTeam InitialTeam begin
	@IDAttribute ID::Int64
	@role BaseStation << Position [1] begin end
	@role InformedExplorer << AbstractRobot [1] begin end
	@role DisasterGuess << Position [0..1] begin end
	@role Recruit << AbstractRobot [0..1] begin end

end

@newDynamicTeam DisasterChainTeam begin
	@IDAttribute ID::Int64
	@role Successor << PerceivedRobot [0..1] begin	
		color::String
	end
	@role Predecessor << PerceivedRobot [0..1] begin 
		status::String
	end
	# Tail of the Relay Chain
	@role BaseStationRelay << Robot <: RelayChainMemberType [0..1] begin end
	# Head of the Relay Chain
	@role Connector << Robot <: RelayChainMemberType [0..1] begin  # is always required, but not always known
		fixedPosition::Position # Position is always fixed and cannot change
	end
	# Intermediate of the Relay Chain (first role for the incomplete state, latter for the completed state)
	@role Relay << Robot <: RelayChainMemberType [0..1] begin end
	@role RelayComplete << Robot <: RelayChainMemberType [0..1] begin end # distinction is necessary to guide the robots in the opposite direction, when the chain is already completed

	# Robots standing around the Disaster
	@role Observer << Robot [0..1] begin end

	@role Disaster << Position [0..1] begin	end
	@role BaseStation << Position [1] begin end
end

@newDynamicTeam ArrangeObserverTeam begin	# required to lead a new Observer Robot around the Disaster to the next free position on the circle
	@IDAttribute ID::Int64
	@role NewObserver << Robot [1] begin end
	@role CurrentObserver << PerceivedRobot [0..1] begin end #  Perceived Observer
	@role CurrentChainLink << PerceivedRobot [0..1] begin end # Perceived Chain Link, if the Chain is complete and the robot has to follo it to the disaster to support the observer crew
end

@newDynamicTeam ArrangeRelayTeam begin  # required to lead a new Relay Robot along the existing chain to its final position
	@IDAttribute ID::Int64
	@role NewRelay << Robot [1] begin end
	@role CurrentRelay << PerceivedRobot [1] begin end # Perceived Relay, in the direction of the baseStation
end