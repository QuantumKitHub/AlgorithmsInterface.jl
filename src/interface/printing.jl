const TREE_MAX_DEPTH = 20

function _show_children(
        io::IO, x::T, prefix::String = "", depth::Int = 0,
    )::Nothing where {T}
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

function Base.show(io::IO, ::MIME"text/plain", x::StoppingCriterion)::Nothing
    show(io, x)
    return nothing
end

Base.show(io::IO, ::MIME"text/plain", x::StopAfterIteration)::Nothing =
    print(io, "iteration >= ", x.max_iterations)

Base.show(io::IO, ::MIME"text/plain", x::StopAfter)::Nothing =
    print(io, "elapsed > ", x.threshold)

Base.show(io::IO, ::MIME"text/plain", x::StopWhenBelow)::Nothing =
    print(io, _quantity_name(x), " <= ", x.threshold)

Base.show(io::IO, ::MIME"text/plain", x::StopWhenAll)::Nothing =
    _show_stopping_group(io, x.criteria, " && ", true)

Base.show(io::IO, ::MIME"text/plain", x::StopWhenAny)::Nothing =
    _show_stopping_group(io, x.criteria, " || ", false)

function _show_stopping_group(io::IO, criteria::Tuple, separator::String, empty_result::Bool)::Nothing
    if isempty(criteria)
        print(io, empty_result)
        return nothing
    end

    print(io, '(')
    for (i, criterion) in enumerate(criteria)
        i > 1 && print(io, separator)
        show(io, MIME"text/plain"(), criterion)
    end
    print(io, ')')
    return nothing
end

"""
    show(io::IO, ::MIME"text/plain", algorithm::Algorithm)

Print an algorithm as a tree with short descriptions of its stopping criteria.
"""
function Base.show(io::IO, ::MIME"text/plain", algorithm::Algorithm)::Nothing
    print(io, sprint(show, typeof(algorithm)))
    if get(io, :compact, false)
        print(io, "(…)")
    else
        _show_children(io, algorithm, get(io, :tree_prefix, ""), get(io, :tree_depth, 0))
    end
    return nothing
end
