/// Exécute du code Python *dans* IRIS (Embedded Python) pour les notebooks.
/// Le code tourne dans le process IRIS de la connexion : les données ne quittent pas le serveur,
/// seul le texte affiché (et la valeur de la dernière expression) revient au notebook.
/// Le module `iris` est déjà importé. L'état (variables) persiste entre deux appels sur la même connexion.
Class Todo.Kernel.Exec
{

/// Exécute <var>code</var> et renvoie un JSON : {"stdout","stderr","result","error","seconds"}.
ClassMethod Run(code As %String) As %String [ Language = python ]
{
    import ast, builtins, contextlib, io, json, time, traceback
    ns = getattr(builtins, "_todo_ns", None)
    if ns is None:
        import iris
        ns = builtins._todo_ns = {"__name__": "__todo__", "iris": iris}
    out, err = io.StringIO(), io.StringIO()
    result, error = None, None
    t0 = time.perf_counter()
    try:
        tree = ast.parse(code, "<cell>", "exec")
        last = tree.body.pop() if tree.body and isinstance(tree.body[-1], ast.Expr) else None
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            exec(compile(tree, "<cell>", "exec"), ns)
            if last is not None:
                value = eval(compile(ast.Expression(last.value), "<cell>", "eval"), ns)
                if value is not None:
                    result = repr(value)
    except BaseException:
        error = traceback.format_exc()
    return json.dumps({"stdout": out.getvalue(), "stderr": err.getvalue(), "result": result,
                       "error": error, "seconds": round(time.perf_counter() - t0, 3)})
}

/// Efface l'état conservé entre les cellules.
ClassMethod Reset() [ Language = python ]
{
    import builtins, iris
    builtins._todo_ns = {"__name__": "__todo__", "iris": iris}
}

}
