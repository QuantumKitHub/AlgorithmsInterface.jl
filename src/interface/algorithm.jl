@doc """
    Algorithm

An abstract type to represent an algorithm.

A concrete algorithm contains all static parameters that characterise the algorithm.
Together with a [`Problem`](@ref) an `Algorithm` subtype should be able to initialize
or reset a [`State`](@ref).

## Properties

Algorithms can contain any number of properties that are needed to define the algorithm,
but should additionally contain the following properties to interact with the stopping criteria.

* `stopping_criterion::StoppingCriterion`

## Example

For a [gradient descent](https://en.wikipedia.org/wiki/Gradient_descent) algorithm
the algorithm would specify which step size selection to use.
"""
abstract type Algorithm end

"""
    show(io::IO, ::MIME"text/plain", algorithm::Algorithm)

Print an algorithm as a tree with short descriptions of its stopping criteria.
"""
function Base.show(io::IO, ::MIME"text/plain", algorithm::Algorithm)
    print(io, sprint(show, typeof(algorithm)))
    if get(io, :compact, false)
        print(io, "(…)")
    else
        _show_children(io, algorithm, get(io, :tree_prefix, ""), get(io, :tree_depth, 0))
    end
    return nothing
end

const TREE_MAX_DEPTH = 20

function _show_children(
        io::IO, x::T, prefix::String = "", depth::Int = 0,
    ) where {T}
    names = propertynames(x)
    isempty(names) && return nothing

    # Bound recursive configurations without tracking object identities.
    if depth >= TREE_MAX_DEPTH
        print(io, '\n', prefix, "…")
        return nothing
    end

    for (i, name) in enumerate(names)
        child = getproperty(x, name)
        is_last = i == length(names)
        connector = is_last ? "└─ " : "├─ "

        print(io, '\n', prefix, connector, name, ": ")

        if child isa Algorithm || child isa StoppingCriterion
            child_prefix = prefix * (is_last ? "   " : "│  ")
            child_io = IOContext(io, :tree_prefix => child_prefix, :tree_depth => depth + 1)
            show(child_io, MIME"text/plain"(), child)
        else
            show(io, child)
        end
    end

    return nothing
end
