using JSON
include("relayChainCROM.jl")
include("functions.jl")

# Team IDs
# InitialTeam: 2
# DisasterChainTeam: 3
# ArrangeRelayTeam: 37
# ArrangeObserverTeam: 77

# Constants
RADIUS = 0.7	 # of the Disaster
RELAY_DISTANCE = 0.7
NEST_AND_PREY_LOADING_RANGE = 0.7  # value must be at least the range of the prey light which is around 0.7
MIN_TRANSFERPOINT_DISTANCE = 0.2   # if to low: robot does not move; if to high: robots never join because of the delayed reaction time
ROBOT_PROXIMITY = 0.2	# distance to the detected light blob of the other robot sufficient for load transfer procedure 

EXPLORATION_POS1 = Position(1.0, -1.0) # do not change to values<0 (otherwise tests may crash)
EXPLORATION_POS2 = Position(4.0, 2.0) 

# Message Types
const CONFIG = normpath(joinpath(@__DIR__, "..", "..", "config", "messages.json"))
include_dependency(CONFIG)
const MESSAGES = JSON.parsefile(CONFIG)

msgName(key) = MESSAGES[key]["name"]

const msg_InformedExplorer     = msgName("InformedExplorer")
const msg_Connector            = msgName("Connector")
const msg_BaseStation          = msgName("BaseStation")
const msg_RelayChainIncomplete = msgName("RelayChainIncomplete")
const msg_RelayChainComplete   = msgName("RelayChainComplete")
const msg_nothing              = msgName("Nothing")
const msg_Disaster             = msgName("Disaster")

# Initials
baseStation = Position(-1.0,1.2)
first_time = true
hint = nothing

function disassignAllRoles()
    if getRoles(robotSelf) !== nothing
        #println(keys(getRoles(robotSelf)[nothing]))
		#disassignRoles(DisasterChainTeam, 3) -> can be left out as far as teams are not nested into each other
		#if getRoles(robotSelf) !== nothing
		teams = keys(getRoles(robotSelf)[nothing])
		for team in teams
			disassignRoles(typeof(team), team.ID )
		end
		#end
    end
end


function mapeLoop(dataMiddle, message, timeout) #::Tuple{Union{Position, Nothing}, Union{String, Nothing}, Union{String, Nothing}}
	global robotSelf, baseStation, first_time
	
	#1. Monitor state and behavior of the robot and implement it into the runtime model

	# add load state of the robot into swarm runtime model
	# if getRoles(robotSelf) !== nothing
	# 	if dataMiddle.load == true
	# 		#println(keys(getRoles(robotSelf)[nothing]))
	# 		teams = keys(getRoles(robotSelf)[nothing])
	# 		for team in teams
	# 			if isempty(getObjectsOfRole(team, Load))
	# 				@changeRoles typeof(team) team.ID begin
	# 					obj >> Load()
	# 				end
	# 				println("load added")
	# 				robotSelf.goalGiven=false
	# 			end
	# 		end
	# 	else 
	# 		#println(keys(getRoles(robotSelf)[nothing]))
	# 		teams = keys(getRoles(robotSelf)[nothing])
	# 		for team in teams
	# 			if !isempty(getObjectsOfRole(team, Load))
	# 				@changeRoles typeof(team) team.ID begin
	# 					obj << Load
	# 				end
	# 				robotSelf.goalGiven=false
	# 			end
	# 		end
	# 	end
	# end

	# if goalReached in SRL switches from true to false --> it is sure, that the goal has been successfully given to the SRL
	if (robotSelf.goalReached && !dataMiddle.goalReached)
		robotSelf.goalGiven = true
	end
	
	# add Information from Single-Robot-Loop into robotSelf data structure of the swarm runtime model
	robotSelf.goalReached=dataMiddle.goalReached
	robotSelf.position.x=dataMiddle.x
	robotSelf.position.y=dataMiddle.y
	robotSelf.proximity=dataMiddle.proximity

	# ---------------------------------------

	#2. Analyse Messages and Robot Data (State) and change swarm runtime model accordingly 
	println("START+++++++++")
	## 00 If Relay Robot detects a robot between itself and the base-station --> assign this as its successor (not relevant for any important movements, only for ColorFlip when chain is fully established)
	## 00 If Successor of a Relay has the Color Magenta --> Trigger Chain Flip and switch its color 
	## 00 If Relay Robot lost one of its Pred or Succ --> Flip Chain back
		#--> drive to Pred. Position to close Lack in the Chain (mentioned in Plan step, if no pred is assigned to a relay robot)

	# 11 Reset Recruit to Explorer, if Informed Robot was lost
	if hasRole(robotSelf, Recruit, InitialTeam) && infoInMessage(message, msg_InformedExplorer) == false 
		disassignRoles(InitialTeam, 2)
	end

	# 11 Update Recruit, if Informed Robot moves
	if hasRole(robotSelf, Recruit, InitialTeam) && infoInMessage(message, msg_InformedExplorer) != false 
		println("update perceived Informed Explorer for Recruit -------------------")
		perceivedRobot = PerceivedRobot("Dummy", infoInMessage(message, msg_InformedExplorer)) 
		@changeRoles InitialTeam 2 begin
			getObjectsOfRole(getDynamicTeam(InitialTeam, 2), InformedExplorer)[1] << InformedExplorer
			perceivedRobot >> InformedExplorer()
		end
	end 


	## 22 ArrangeRelay: Relay perceived which is closer to the base than the current one --> assign new relay (Action updates the goal pos)
	if hasRole(robotSelf, NewRelay, ArrangeRelayTeam) 
		currentRelay = getObjectsOfRole(getDynamicTeam(ArrangeRelayTeam, 37), CurrentRelay)[1]
		perceivedRelayPos = infoInMessage(message, msg_RelayChainIncomplete) != false ? infoInMessage(message, msg_RelayChainIncomplete) : infoInMessage(message, msg_Connector)
		if perceivedRelayPos != false && getDistance(perceivedRelayPos, baseStation) < getDistance(currentRelay.position, baseStation) # TODO: form second distance directly into RoleAttribute of the currentRelay
			println("update Current Relay pos")
			perceivedRobot = PerceivedRobot("Dummy", perceivedRelayPos) 
			@changeRoles ArrangeRelayTeam 37 begin
				currentRelay << CurrentRelay
				perceivedRobot >> CurrentRelay()
			end
			print("CurrentRelay updated")
		# if nextRelayPos is reached and no other relay closer to the baseStation found --> disassign ArrangeRelayTeam
		elseif robotSelf.goalReached
			@changeRoles DisasterChainTeam 3 begin
				currentRelay >> Predecessor("incomplete")
			end
			disassignRoles(ArrangeRelayTeam, 37)
			println("final Relay position reached")
		end
	end

	# A) Hint received:
		# - asign Initial Team (robot self = informed Explorer, Disaster Guess = rec. Pos, BaseStation = Nest, Recruit = nothing )
		# - Informed explorer has to expose Color for recruitment
		# Action: drive to the Disaster (not to fast to give Recruits the oportunity to follow?)
	if robotSelf.name == "fb_0" && getRoles(robotSelf) == nothing
		hint = Position(5,1) # TODO bring back to the beginnig and make this available for all robots
		@assignRoles InitialTeam begin
			name = 2
			baseStation >> BaseStation()
			robotSelf >> InformedExplorer()
			hint >> DisasterGuess()
		end 

	# B) Informed Explorer Perceived: become a recruit in that team
	# - assign Initial Team: (robotSelf = Recruit, Base Station, percRobot = Informed Explorer)
	# Action: Follow the Informed Robot - drive to its position
	elseif getRoles(robotSelf) == nothing && infoInMessage(message, msg_InformedExplorer) != false 
		perceivedRobot = PerceivedRobot("Dummy", infoInMessage(message, msg_InformedExplorer)) 
		@assignRoles InitialTeam begin
			name = 2
			baseStation >> BaseStation()
			perceivedRobot >> InformedExplorer()
			robotSelf >> Recruit()
		end 
		println("become recruit and follow informed explorer")
		
		
		
	# D) Robot Perceives Observer --> assign itself as additional Observer + assign the arrangeTeam for driving to the free position
		# - disassign current role (or initial Team) 
		# - assign Observer Role (or new DisasterChainTeam with Observer Role)
		# Action Observer: drive around the Disaster and stay connected with exactly one Observer/Connector 
			# no concrete position but a task --> 	
			# goal fulfilled, when robot is in the distance of MAX-LightRange from another Observer AND perceives another observer/connector not closer than this range 	
		# SPECIAL Case: Robot perceives only an observer --> drive to it in the first place (Which team? -> ArrangeObserver: Disaster is optional)

	# C) Disaster perceived: become first Connector
		# - assign DisasterChainTeam (robotSelf = Connector, Disaster-pos, Base Station-pos)
		# Action: drive to the connector Position (has to be calculated and stored directly at assignment - fixed Position)
	elseif !hasRole(robotSelf, Connector, DisasterChainTeam) && infoInMessage(message, msg_Disaster) != false && infoInMessage(message, msg_Connector)==false
		#case 1: former recruit/informed Explorer --> diassign InitialTeam
		if getDynamicTeam(InitialTeam, 2) !== nothing
			disassignRoles(InitialTeam, 2)
		end
		# case 2: robot is in no team --> assign DisasterChainTeam with robot as Connector (if other Connector is perceived --> robot becomes observer)
		if getRoles(robotSelf) == nothing
			disasterPos = infoInMessage(message, msg_Disaster)
			@assignRoles DisasterChainTeam begin
				name = 3
				baseStation >> BaseStation()
				robotSelf >> Connector(getPositionOnBaseLine(disasterPos, RADIUS))
				disasterPos >> Disaster()
			end
		else
		# TODO: handle the case when the robot is a relay and the connector fails --> relay drives to replace the connector and is in DisasterchainTeam
			println("unexpected case at connector assignment ---------------------------  ---------")	
			println(getRoles(robotSelf))
		end
	
	# E) perceive Complete Relay Chain (whilst being in Arrange Relay Team)
		# - assign itself the arrange observer team 
		# - assign perceived part of the chain to the current observer role
		# Action: drive in disaster direction along the chain
	elseif infoInMessage(message, msg_RelayChainComplete) != false && (getRoles(robotSelf) == nothing || hasRole(robotSelf, NewRelay, ArrangeRelayTeam)) 
		disassignAllRoles()
		perceivedChainLink = PerceivedRobot("Dummy", infoInMessage(message, msg_RelayChainComplete))
		@assignRoles ArrangeObserverTeam begin
			name = 77
			robotSelf >> NewObserver()
			perceivedChainLink >> CurrentChainLink()
		end
		println("arrange observer started from Completet Chain on")


	# F) Perceive part of the Relay Chain (or Connector) without being part of it
		# - assign itself as Connector in the DisasterChainTeam and additionally in the RelayArrange Team
		# Action: drive to free position in direction of the BaseStation
	elseif !hasRole(robotSelf, Relay, DisasterChainTeam) && (infoInMessage(message, msg_Connector) != false || infoInMessage(message, msg_RelayChainIncomplete) != false)
		# case 1: former recruit/informed Explorer --> diassign InitialTeam
		if getDynamicTeam(InitialTeam, 2) !== nothing
			disassignRoles(InitialTeam, 2)
		end
		# case 2: robot is in no team --> assign DisasterChainTeam
		if getRoles(robotSelf) == nothing
			@assignRoles DisasterChainTeam begin
				name = 3
				baseStation >> BaseStation()
				robotSelf >> Relay()
			end
			# assign closest relayChain Segment (MSG-component always returns only the closest perceived Relay)
			perceivedRelayPos = infoInMessage(message, msg_RelayChainIncomplete) != false ? infoInMessage(message, msg_RelayChainIncomplete) : infoInMessage(message, msg_Connector)
			perceivedRobot = PerceivedRobot("Dummy", perceivedRelayPos) 
			@assignRoles ArrangeRelayTeam begin
				name = 37
				robotSelf >> NewRelay()
				perceivedRobot >> CurrentRelay() # assign the perceived relay, the robot has drive past 
			end
		else
			println("unexpected case - --------------------------- "*robotSelf.name *"---------")	
			println(getRoles(robotSelf))
		end
	

	# G) Robot Detects the BaseStation and a part of the Relay Chain:
		# - assign itself as BaseStationRelay and disassign other Relay Role
		# - Trigger: CHAIN FLIP!!!!! -------------------------------------------------- 
	elseif infoInMessage(message, msg_BaseStation)!=false && hasRole(robotSelf, NewRelay, ArrangeRelayTeam)
		@changeRoles DisasterChainTeam 3 begin
			robotSelf << Relay
			robotSelf >> BaseStationRelay()
			currentRelay >> Predecessor("incomplete")
		end
		disassignRoles(ArrangeRelayTeam, 37)

	

	# H) Chain Flip: if the successor shows RelayChainComplete 
		# - change role of itself to RelayComplete
		# INFO: the condition which checks whether the pred is gone must stand in front 
	elseif infoInMessage(message, msg_RelayChainComplete) != false && hasRole(robotSelf, Relay, DisasterChainTeam)
		@changeRoles DisasterChainTeam 3 begin
			robotSelf << Relay
			robotSelf >> RelayComplete()
		end
		println("switch to complete")
	end

	#3. Plan:

	# 00 Failover
	#if robotSelf = Relay && robotSelf != NewRelay && getRolesOfTeam(DisasterChain).Predecessor.status == lost
	#	return Pred.pos = reobotSelf.pos-baseStation + Distance, "driving", msg_RelayChainIncomplete


#=
	#println(getFirstTeam(robotSelf))
	if timeout
		println("timeout incoming")
		robotSelf.goalGiven = false
	end

	# perceived ChainMember is no longer in proximity --> switch back to driving state
	if hasRole(robotSelf, JoinChainMember, JoinChainTeam) && !robotSelf.proximity && !robotSelf.load
		# switch attribute of the JoinChainMember to LoadingActivated = false
		@changeRoles JoinChainTeam 37 begin
			robotSelf << JoinChainMember
			robotSelf >> JoinChainMember(false)
		end	
	end

	
=#
	#3. Plan ascertain the subsequent behavior based on the current state of the swarm runtime model

	# 0 Exploration
	areaPos1 = EXPLORATION_POS1
	areaPos2 = EXPLORATION_POS2
	if getRoles(robotSelf) === nothing
		position = Position(rand(areaPos1.x:areaPos2.x),rand(areaPos1.y:areaPos2.y))
		while getDistance(position, robotSelf.position) <= MIN_TRANSFERPOINT_DISTANCE
			position = Position(rand(areaPos1.x:areaPos2.x),rand(areaPos1.y:areaPos2.y))
			#println("same Position")
		end
		println("drive randomly "*string(position))
		open("time.txt", "a") do file
			if first_time 
				write(file, "First Exploration")
				first_time = false
			end
		end
		return position, "driving", msg_nothing
	end


	# 1 Robot is Informed Explorer
	if hasRole(robotSelf, InformedExplorer, InitialTeam)
		disasterPos = getObjectsOfRole(getDynamicTeam(InitialTeam, 2), DisasterGuess)[1]
		connectorPos = getPositionOnBaseLine(disasterPos, RADIUS)
		return connectorPos, "driving", msg_InformedExplorer
	
	elseif hasRole(robotSelf, Recruit, InitialTeam)
		leaderPos = getObjectsOfRole(getDynamicTeam(InitialTeam, 2), InformedExplorer)[1].position
		return leaderPos, "following", msg_nothing

	elseif hasRole(robotSelf, Connector, DisasterChainTeam)
		#disasterPos = getObjectsOfRole(getDynamicTeam(InitialTeam, 2), DisasterGuess)[1]
		#connectorPos = getPositionOnBaseLine(disasterPos, RADIUS)

		pos = getRoleOfTeam(getDynamicTeam(DisasterChainTeam, 3), Connector).fixedPosition

		return pos, "driving", msg_Connector

	elseif hasRole(robotSelf, NewObserver, ArrangeObserverTeam)
		chainLink = getObjectsOfRole(getDynamicTeam(ArrangeObserverTeam, 77), CurrentChainLink)
		if chainLink != nothing 
			nextChainLinkPos = getPositionOnBaseLine(chainLink[1].position, -RELAY_DISTANCE, 0.4)
			return nextChainLinkPos, "driving", msg_nothing # TODO -> shift to the end
		else
			println("-------------------observerPOS Calc not done now################")
		end

	elseif hasRole(robotSelf, NewRelay, ArrangeRelayTeam)
		currentRelayPos = getObjectsOfRole(getDynamicTeam(ArrangeRelayTeam, 37), CurrentRelay)[1].position
		nextRelayPos = getPositionOnBaseLine(currentRelayPos, RELAY_DISTANCE)
		return nextRelayPos, "driving", msg_nothing
		
	# Robot in relay has to stay close to its predecessor but on its distant position from it
	elseif hasRole(robotSelf, Relay, DisasterChainTeam)
		predecessorPos = getObjectsOfRole(getDynamicTeam(DisasterChainTeam, 3), Predecessor)[1].position
		relayPos = getPositionOnBaseLine(predecessorPos, RELAY_DISTANCE)
		return relayPos, "driving", msg_RelayChainIncomplete
	
	elseif hasRole(robotSelf, RelayComplete, DisasterChainTeam)
		predecessorPos = getObjectsOfRole(getDynamicTeam(DisasterChainTeam, 3), Predecessor)[1].position
		relayPos = getPositionOnBaseLine(predecessorPos, RELAY_DISTANCE)
		return relayPos, "driving", msg_RelayChainComplete
	
	# Robot in BaseStation Relay role works similar to above, but initializes the CHAIN FLIP by exposing the complete Message
	# (Succesors will follow hopefully :) )
	elseif hasRole(robotSelf, BaseStationRelay, DisasterChainTeam)
		predecessorPos = getObjectsOfRole(getDynamicTeam(DisasterChainTeam, 3), Predecessor)[1].position
		baseStationrelayPos = 0.5*(predecessorPos+baseStation) # calculate the Midpoint
		print("base Station Relay pos ")
		println(baseStationrelayPos)
		return baseStationrelayPos, "driving", msg_RelayChainComplete

	#=	

	# 2 Roboter ist in ChainMember(Join) (Robot with load is always ChainMember!!!)
	elseif hasRole(robotSelf, ChainMember, JoinChainTeam)
		robotSelf.waiting = true
		if getRoleOfTeam(getDynamicTeam(JoinChainTeam, 77), JoinChainMember).loadActive == true
			return (nothing, "unload", msg_Chainmember_Join)
		end
		return (nothing, "waiting", msg_Chainmember_Join)

	# 3 Robot is in SingleRobotChain Team 
	elseif hasRole(robotSelf, ChainMember, SingleRobotChainTeam) && !robotSelf.load && !robotSelf.goalReached
		robotSelf.goalGiven = true
		pos = getObjectsOfRole(getDynamicTeam(SingleRobotChainTeam, 2), Prey)[1]
		return pos, "driving", msg_nothing
	
	elseif robotSelf.load && !robotSelf.goalGiven
		# robot released/received load before reaching the goal --> set goalGiven to true
		if !robotSelf.goalReached 
			robotSelf.goalGiven = true
		end
		# Robot is in SingleRobotChain Team or in the Tail role --> drive to nest
		if hasRole(robotSelf, ChainMember, SingleRobotChainTeam) || hasRole(robotSelf, Tail, ChainTeam)
			pos = getObjectsOfRole(getDynamicTeam(ChainTeam, 3), Nest)[1]
		# Robot is Head or Intermediate --> drive to transferpoint
		else
			pos = getRoleOfTeam(getDynamicTeam(ChainTeam, 3), Successor).transferpointRelease
		end
		return pos, "driving", msg_robotWithLoad
	
	elseif !robotSelf.load && !robotSelf.goalGiven
		# robot has released/received load before reaching the goal --> set goalGiven to true
		if !robotSelf.goalReached 
			robotSelf.goalGiven = true
		end
		println("Load released")
		# Robot is in SingleRobotChain Team or in the Head role --> drive to Prey
		if hasRole(robotSelf, ChainMember, SingleRobotChainTeam) || hasRole(robotSelf, Head, ChainTeam)
			pos = getObjectsOfRole(getFirstTeam(robotSelf), Prey)[1]
		# Robot is Tail or Intermediate --> drive to transferpoint
		else
			pos = getRoleOfTeam(getDynamicTeam(ChainTeam, 3), Predecessor).transferpointReceive
		end
		return pos, "driving", msg_nothing

	=# 

	# Any goal reached --> waiting
	elseif robotSelf.goalReached
		#println("Roles: " * string(keys(getRoles(robotSelf)[nothing])) * " wait")
		robotSelf.waiting = true
		#load at the prey
		if !robotSelf.load && (hasRole(robotSelf, ChainMember, SingleRobotChainTeam) || hasRole(robotSelf, Head, ChainTeam))
			pos = getObjectsOfRole(getFirstTeam(robotSelf), Prey)[1]
			if getDistance(pos, robotSelf.position) <= NEST_AND_PREY_LOADING_RANGE
				return (nothing, "load", nothing)
			end
		end
		#unload at nest
		if getDistance(nest, robotSelf.position) <= NEST_AND_PREY_LOADING_RANGE
			println("unloaded at nest")
			return (nothing, "unload", nothing)
		end
		return nothing, "waiting", nothing
	end
end

