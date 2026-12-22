using AlgorithmsInterface
using Dates: Second
using Test

# Give displayed type names a stable path outside the test runner's anonymous module.
@eval Main module AlgorithmTreeFixtures
using AlgorithmsInterface

# A leaf with a field whose type depends on its value.
struct Leaf{T} <: Algorithm
    value::T
end
struct Empty <: Algorithm end

# The nested display example gives each algorithm its own stopping criterion.
struct Inner{S <: StoppingCriterion} <: Algorithm
    step_size::Float64
    stopping_criterion::S
end

struct Outer{A <: Algorithm, S <: StoppingCriterion} <: Algorithm
    inner::A
    stopping_criterion::S
end

# Expose a computed property instead of the internal storage field.
struct PublicOptions <: Algorithm
    storage::Float64
end
Base.propertynames(::PublicOptions)::Tuple{Symbol} = (:tolerance,)
function Base.getproperty(x::PublicOptions, name::Symbol)::Float64
    return name === :tolerance ? 2getfield(x, :storage) : getfield(x, name)
end

# This is a leaf, even though it has properties of its own.
struct PlainValue
    number::Int
end

struct MultilineValue end
Base.show(io::IO, ::MIME"text/plain", ::MultilineValue) = print(io, "first line\nsecond line")

struct MultilineCriterion <: StoppingCriterion end
Base.show(io::IO, ::MIME"text/plain", ::MultilineCriterion) = print(io, "condition\ndetails")

# A downstream criterion can supply its own plain-text display.
struct CustomCriterion <: StoppingCriterion end
function Base.show(io::IO, ::MIME"text/plain", ::CustomCriterion)::Nothing
    print(io, "custom stopping condition")
    return nothing
end

# No custom display: the fallback must keep constructor-style printing.
struct StopWhenStalled <: StoppingCriterion
    window::Int
    rtol::Float64
end

function relative_error(::Problem, ::Algorithm, state::State)::Float64
    return abs(state.iterate)
end

end

using Main: AlgorithmTreeFixtures
const TreeFixtures = AlgorithmTreeFixtures

@testset "Nested tree display" begin
    # Build the object with ordinary constructors. These checks need no input macro.
    algorithm = TreeFixtures.Outer(
        TreeFixtures.Inner(0.1, StopAfterIteration(10)), StopAfterIteration(20)
    )
    # Type headers follow Base.show, including parameters and default qualification.
    outer_name = sprint(show, typeof(algorithm))
    inner_name = sprint(show, typeof(algorithm.inner))
    unicode_tree = """
    $(outer_name)
    ├─ inner: $(inner_name)
    │  ├─ step_size: 0.1
    │  └─ stopping_criterion: iteration >= 10
    └─ stopping_criterion: iteration >= 20
    """
    @test repr("text/plain", algorithm) == chomp(unicode_tree)

    # Compact display omits children.
    @test repr("text/plain", algorithm; context = :compact => true) == outer_name * "(…)"
end

@testset "An algorithm without properties prints only its type name" begin
    @test repr("text/plain", TreeFixtures.Empty()) == "Main.AlgorithmTreeFixtures.Empty"
end

@testset "A repeated child prints on both branches" begin
    shared = StopAfterIteration(10)
    algorithm = TreeFixtures.Outer(TreeFixtures.Inner(0.1, shared), shared)
    expected = """
    $(sprint(show, typeof(algorithm)))
    ├─ inner: $(sprint(show, typeof(algorithm.inner)))
    │  ├─ step_size: 0.1
    │  └─ stopping_criterion: iteration >= 10
    └─ stopping_criterion: iteration >= 10
    """
    @test repr("text/plain", algorithm) == chomp(expected)
end

@testset "Stopping descriptions" begin
    @test repr("text/plain", StopAfterIteration(10)) == "iteration >= 10"
    @test repr("text/plain", StopAfter(Second(30))) == "elapsed > 30 seconds"
    @test repr("text/plain", StopWhenBelow(TreeFixtures.relative_error, 1e-8)) ==
        "relative_error <= 1.0e-8"
    @test repr("text/plain", TreeFixtures.StopWhenStalled(5, 1e-8)) ==
        "Main.AlgorithmTreeFixtures.StopWhenStalled(5, 1.0e-8)"
end

@testset "Stopping conditions with AND and OR" begin
    iterations = StopAfterIteration(10)
    tolerance = StopWhenBelow(TreeFixtures.relative_error, 1e-8)

    for (criterion, description) in (
            (iterations & tolerance, """
            AND
            ├─ iteration >= 10
            └─ relative_error <= 1.0e-8
            """),
            (iterations | tolerance, """
            OR
            ├─ iteration >= 10
            └─ relative_error <= 1.0e-8
            """),
            ((iterations & tolerance) | StopAfterIteration(100), """
            OR
            ├─ AND
            │  ├─ iteration >= 10
            │  └─ relative_error <= 1.0e-8
            └─ iteration >= 100
            """),
            ((iterations | tolerance) & StopAfterIteration(100), """
            AND
            ├─ OR
            │  ├─ iteration >= 10
            │  └─ relative_error <= 1.0e-8
            └─ iteration >= 100
            """),
            (iterations & (tolerance | StopAfterIteration(100)), """
            AND
            ├─ iteration >= 10
            └─ OR
               ├─ relative_error <= 1.0e-8
               └─ iteration >= 100
            """),
            (TreeFixtures.CustomCriterion() | iterations, """
            OR
            ├─ custom stopping condition
            └─ iteration >= 10
            """),
            (TreeFixtures.MultilineCriterion() & TreeFixtures.MultilineCriterion(), """
            AND
            ├─ condition
            │  details
            └─ condition
               details
            """),
        )
        @test repr("text/plain", criterion) == chomp(description)
        @test repr("text/plain", criterion; context = :compact => true) == chomp(description)
    end

    @test repr("text/plain", StopWhenAll()) == "true"
    @test repr("text/plain", StopWhenAny()) == "false"
    @test repr("text/plain", StopWhenAll(iterations)) == chomp("""
    AND
    └─ iteration >= 10
    """)
    @test repr("text/plain", StopWhenAny(iterations)) == chomp("""
    OR
    └─ iteration >= 10
    """)

    criterion = (iterations & tolerance) | StopAfterIteration(100)
    algorithm = TreeFixtures.Outer(TreeFixtures.Inner(0.1, criterion), StopAfterIteration(200))
    expected = """
    $(sprint(show, typeof(algorithm)))
    ├─ inner: $(sprint(show, typeof(algorithm.inner)))
    │  ├─ step_size: 0.1
    │  └─ stopping_criterion: OR
    │     ├─ AND
    │     │  ├─ iteration >= 10
    │     │  └─ relative_error <= 1.0e-8
    │     └─ iteration >= 100
    └─ stopping_criterion: iteration >= 200
    """
    @test repr("text/plain", algorithm) == chomp(expected)
end

@testset "The algorithm uses the criterion's display method" begin
    algorithm = TreeFixtures.Inner(0.1, TreeFixtures.CustomCriterion())
    expected = """
    $(sprint(show, typeof(algorithm)))
    ├─ step_size: 0.1
    └─ stopping_criterion: custom stopping condition
    """
    @test repr("text/plain", algorithm) == chomp(expected)
end

@testset "Multiline children are indented by their parent" begin
    inner = TreeFixtures.Leaf(TreeFixtures.MultilineValue())
    algorithm = TreeFixtures.Outer(inner, TreeFixtures.MultilineCriterion())
    expected = """
    $(sprint(show, typeof(algorithm)))
    ├─ inner: $(sprint(show, typeof(inner)))
    │  └─ value: first line
    │     second line
    └─ stopping_criterion: condition
       details
    """
    @test repr("text/plain", algorithm) == chomp(expected)
end

@testset "Public properties and ordinary leaf values" begin
    algorithm = TreeFixtures.PublicOptions(0.25)
    expected = """
    $(sprint(show, typeof(algorithm)))
    └─ tolerance: 0.5
    """
    @test repr("text/plain", algorithm) == chomp(expected)

    # Literal expected values make quoting and leaf formatting visible here.
    for (value, printed) in (
            (0.125, "0.125"),
            ("hello", "\"hello\""),
            ((1, 2), "(1, 2)"),
            (TreeFixtures.PlainValue(7), "$(sprint(show, TreeFixtures.PlainValue))(7)"),
        )
        algorithm = TreeFixtures.Leaf(value)
        expected = """
        $(sprint(show, typeof(algorithm)))
        └─ value: $(printed)
        """
        @test repr("text/plain", algorithm) == chomp(expected)
    end

    # Unrelated types keep their ordinary display.
    value = TreeFixtures.PlainValue(7)
    @test sprint(show, MIME"text/plain"(), value) == sprint(show, value)
end
