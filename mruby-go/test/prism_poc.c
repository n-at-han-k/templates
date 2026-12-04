#include <mruby.h>
#include <prism.h>
#include <stdio.h>
#include <string.h>

/* Prism's allocations inside mruby route through mrb_malloc(global_mrb, ...)
   (see mruby-compiler/include/prism_xallocator.h), so a live mrb_state has to
   be parked here before any pm_* call. */
extern mrb_state *global_mrb;

static const char *type_name(pm_node_type_t t) {
  switch (t) {
    case PM_PROGRAM_NODE:    return "PM_PROGRAM_NODE";
    case PM_STATEMENTS_NODE: return "PM_STATEMENTS_NODE";
    case PM_CALL_NODE:       return "PM_CALL_NODE";
    case PM_INTEGER_NODE:    return "PM_INTEGER_NODE";
    default:                 return "(other)";
  }
}

int main(void) {
  mrb_state *mrb = mrb_open();
  if (!mrb) { fprintf(stderr, "mrb_open failed\n"); return 1; }
  global_mrb = mrb;

  const char *src = "puts [1, 2].map { it * 2 }";
  pm_arena_t *arena = pm_arena_new();
  pm_parser_t *parser = pm_parser_new(arena, (const uint8_t *)src, strlen(src), NULL);

  pm_node_t *root = pm_parse(parser);
  printf("source      : %s\n", src);
  printf("root type   : %d %s\n", root->type, type_name(root->type));

  pm_program_node_t *prog = (pm_program_node_t *)root;
  pm_statements_node_t *stmts = prog->statements;
  printf("statements  : %zu top-level\n", stmts->body.size);
  for (size_t i = 0; i < stmts->body.size; i++) {
    pm_node_t *n = stmts->body.nodes[i];
    printf("  [%zu] type %d %s\n", i, n->type, type_name(n->type));
  }
  printf("errors      : %zu\n", pm_parser_errors_size(parser));

  pm_parser_free(parser);
  pm_arena_free(arena);
  mrb_close(mrb);
  printf("OK: parsed Ruby with mruby's own Prism\n");
  return 0;
}
