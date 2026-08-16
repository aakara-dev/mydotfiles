---
name: sql-lineage
description: >-
  Build table- and column-level lineage for SQL, dbt models, and Spark pipelines,
  and render it as a Mermaid or Graphviz diagram. Use when the user asks where a
  table comes from, what breaks if a column changes, for an impact analysis, a
  data model diagram, or a lineage graph.
allowed-tools: Bash(sqllineage:*), Bash(sqlglot:*), Bash(dbt ls:*), Bash(dot:*), Read, Grep, Glob, Write
---

# sql-lineage — where does this table come from, and what breaks if I change it?

## Instructions

1. **Establish scope.** Ask which of these the user wants if it is not obvious:
   - upstream (what feeds this table)
   - downstream (what breaks if I change it)
   - both, for a single table or an entire directory of SQL

2. **Pick the right extractor.**

   | Source | Tool |
   |--------|------|
   | Raw `.sql` files | `sqllineage -v -f <file> --dialect <oracle\|postgres\|sparksql>` |
   | Whole directory | `sqllineage -v -d <dir> --dialect <dialect>` |
   | dbt project | `dbt ls --select +<model>+ --resource-type model` |
   | PySpark job | read the source; trace `spark.read`/`saveAsTable`/`.write` calls |
   | Need column-level | `sqlglot` — `lineage("col", sql, dialect=...)` |

   The shell already wraps these: `lineage <file.sql>`, `lineage --graph <file.sql>`,
   `lineage-mermaid <file.sql>`, `dbtdeps <model>`.

3. **Always state the dialect you used.** Oracle and Spark SQL parse differently
   and a wrong dialect silently produces wrong lineage. Default to
   `$SQLFLUFF_DIALECT` and say which one you picked.

4. **Render.** Prefer Mermaid — it pastes straight into Confluence, a Markdown
   doc, or a PR description:

   ```mermaid
   graph LR
       raw_orders[(raw.orders)] --> stg_orders[stg_orders]
       raw_customers[(raw.customers)] --> stg_customers[stg_customers]
       stg_orders --> fct_orders[fct_orders]
       stg_customers --> fct_orders
   ```

   Use `[(name)]` for source tables, `[name]` for models, `{{name}}` for views.
   For anything over ~25 nodes, emit Graphviz and render an SVG instead.

5. **For impact analysis, be concrete.** List the affected objects with what
   specifically breaks — a dropped column, a changed type, a renamed key — not
   just the dependency list.

## Column-level lineage

```python
from sqlglot.lineage import lineage
node = lineage("total_amount", sql, dialect="oracle")
print(repr(node))  # walk node.downstream for the full tree
```

Use this when the question is "which upstream column feeds this one", which
table-level lineage cannot answer.

## Do not

- Do not guess lineage from table names. Parse the SQL.
- Do not run anything against a live database to discover lineage — parse files.
- Do not claim completeness when dynamic SQL, `EXECUTE IMMEDIATE`, or string-built
  queries are present; call those out as gaps.
