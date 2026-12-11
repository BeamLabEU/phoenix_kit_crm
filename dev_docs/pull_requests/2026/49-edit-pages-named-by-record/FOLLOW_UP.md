# PR 49 follow-up

- Merged with a fix for the review's first finding: on a core without `page_heading` (every released core at the time, 3.11.0 included) the edit page keeps the record as a linked crumb, through `PhoenixKitCRM.Web.EditHeader`. The same helper replaces the four copies of the naming rule.
- To do when the core release that carries `PhoenixKitWeb.PageHeading` becomes this module's floor: delete the fallback clauses of `EditHeader.assigns/4` and `supported?/0`, and the `else` branches of the four LiveView tests.
