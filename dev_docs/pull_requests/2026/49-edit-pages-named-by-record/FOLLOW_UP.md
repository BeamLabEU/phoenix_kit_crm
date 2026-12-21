# PR 49 follow-up

- Merged with a fix for the review's first finding: on a core without `page_heading` (every released core at the time, 3.11.0 included) the edit page keeps the record as a linked crumb, through `PhoenixKitCRM.Web.EditHeader`. The same helper replaces the four copies of the naming rule.
- To do when the core release that carries `PhoenixKitWeb.PageHeading` becomes this module's floor: delete the fallback clauses of `EditHeader.assigns/4` and `supported?/0`, and the `else` branches of the four LiveView tests. **Done in `8aa8d97` ("Bump version to 0.23.0")**: the floor rose to core 3.13.0, `EditHeader.assign_edit/4` now delegates to `PhoenixKitWeb.PageHeading.assign_edit/3`, and the fallback branches are gone from the module and the four LiveView tests.
