const TREE_MAX_DEPTH = 20

function _tree_children(x::T)::Base.Generator where {T}
    return ((name, getproperty(x, name)) for name in propertynames(x))
end

function _tree_children(criteria::Tuple)::Base.Generator
    return ((nothing, criterion) for criterion in criteria)
end

function _show_children(
        io::IO, x::T, prefix::String = "", depth::Int = 0,
    )::Nothing where {T}
    children = _tree_children(x)
    length(children) == 0 && return nothing

    # Bound recursive configurations without tracking object identities.
    if depth >= TREE_MAX_DEPTH
        print(io, '\n', prefix, "…")
        return nothing
    end

    for (i, (label, child)) in enumerate(children)
        is_last = i == length(children)
        connector = is_last ? "└─ " : "├─ "

        print(io, '\n', prefix, connector)
        isnothing(label) || print(io, label, ": ")

        if child isa Algorithm || child isa StoppingCriterion
            column = is_last ? "   " : "│  "
            child_prefix = prefix * column
            child_io = IOContext(io, :tree_prefix => child_prefix, :tree_depth => depth + 1)
            show(child_io, MIME"text/plain"(), child)
        else
            show(io, child)
        end
    end

    return nothing
end

function _show_tree_body(io::IO, x::T)::Nothing where {T}
    if get(io, :compact, false)
        print(io, "(…)")
    else
        _show_children(io, x, get(io, :tree_prefix, ""), get(io, :tree_depth, 0))
    end
    return nothing
end

function Base.show(io::IO, ::MIME"text/plain", x::StoppingCriterion)::Nothing
    print(io, sprint(show, typeof(x)))
    _show_tree_body(io, x)
    return nothing
end

function Base.show(io::IO, ::MIME"text/plain", x::StopWhenAll)::Nothing
    print(io, "StopWhenAll (AND)")
    get(io, :compact, false) || _show_tree_body(io, x.criteria)
    return nothing
end

function Base.show(io::IO, ::MIME"text/plain", x::StopWhenAny)::Nothing
    print(io, "StopWhenAny (OR)")
    get(io, :compact, false) || _show_tree_body(io, x.criteria)
    return nothing
end

"""
    show(io::IO, ::MIME"text/plain", algorithm::Algorithm)

Print an algorithm as a tree, expanding nested algorithms and stopping criteria.
"""
function Base.show(io::IO, ::MIME"text/plain", algorithm::Algorithm)::Nothing
    print(io, sprint(show, typeof(algorithm)))
    _show_tree_body(io, algorithm)
    return nothing
end
