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
        _show_children(io, algorithm, get(io, :tree_prefix, ""))
    end
    return nothing
end

function _show_children(
        io::IO, x::T, prefix::String = "",
    ) where {T}
    names = propertynames(x)
    isempty(names) && return nothing

    for (i, name) in enumerate(names)
        child = getproperty(x, name)
        is_last = i == length(names)
        connector = is_last ? "└─ " : "├─ "

        print(io, '\n', prefix, connector, name, ": ")

        if child isa Algorithm || child isa StoppingCriterion
            child_prefix = prefix * (is_last ? "   " : "│  ")
            child_io = IOContext(io, :tree_prefix => child_prefix)
            show(child_io, MIME"text/plain"(), child)
        else
            show(io, child)
        end
    end

    return nothing
end
