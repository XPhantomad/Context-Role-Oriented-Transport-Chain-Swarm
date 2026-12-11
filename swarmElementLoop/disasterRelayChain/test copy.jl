include("../src/Contexts.jl")
using .Contexts

@newContext Charging
@newContext Banking

@context Banking function increase()
	println("tsst")
end

@context Charging function increase()
	println("nothing")
end

activateContext(Charging)

c = getActiveContexts()[1]
@context c increase()

deactivateContext(Charging)
activateContext(Banking)

@context Banking increase()

println(string(nothing))