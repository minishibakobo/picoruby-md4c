#if !defined(PICORB_VM_MRUBY)
#error "picoruby-md4c supports the mruby VM (PICORB_VM_MRUBY) only"
#endif

#include <limits.h>
#include <string.h>

#include "md4c.h"
#include "md4c-html.h"

#include "mruby.h"
#include "mruby/array.h"
#include "mruby/hash.h"
#include "mruby/string.h"

enum {
  EV_ENTER_BLOCK = 0,
  EV_LEAVE_BLOCK,
  EV_ENTER_SPAN,
  EV_LEAVE_SPAN,
  EV_TEXT
};

typedef struct {
  mrb_state *mrb;
  mrb_value events;
} events_ctx;

static mrb_value
attr_str(mrb_state *mrb, const MD_ATTRIBUTE *attr)
{
  if (attr->text == NULL) return mrb_nil_value();
  return mrb_str_new(mrb, attr->text, attr->size);
}

static mrb_value
char_str(mrb_state *mrb, MD_CHAR c)
{
  if (c == 0) return mrb_nil_value();
  return mrb_str_new(mrb, &c, 1);
}

static void
hset(mrb_state *mrb, mrb_value h, const char *key, mrb_value v)
{
  mrb_hash_set(mrb, h, mrb_symbol_value(mrb_intern_cstr(mrb, key)), v);
}

static mrb_value
block_detail(mrb_state *mrb, MD_BLOCKTYPE type, void *detail)
{
  mrb_value h = mrb_hash_new(mrb);
  switch (type) {
  case MD_BLOCK_UL: {
    MD_BLOCK_UL_DETAIL *d = (MD_BLOCK_UL_DETAIL *)detail;
    hset(mrb, h, "tight", mrb_bool_value(d->is_tight));
    hset(mrb, h, "mark", char_str(mrb, d->mark));
    return h;
  }
  case MD_BLOCK_OL: {
    MD_BLOCK_OL_DETAIL *d = (MD_BLOCK_OL_DETAIL *)detail;
    hset(mrb, h, "tight", mrb_bool_value(d->is_tight));
    hset(mrb, h, "start", mrb_fixnum_value(d->start));
    hset(mrb, h, "delimiter", char_str(mrb, d->mark_delimiter));
    return h;
  }
  case MD_BLOCK_LI: {
    MD_BLOCK_LI_DETAIL *d = (MD_BLOCK_LI_DETAIL *)detail;
    hset(mrb, h, "task", mrb_bool_value(d->is_task));
    hset(mrb, h, "checked", mrb_bool_value(d->is_task && (d->task_mark == 'x' || d->task_mark == 'X')));
    return h;
  }
  case MD_BLOCK_H: {
    MD_BLOCK_H_DETAIL *d = (MD_BLOCK_H_DETAIL *)detail;
    hset(mrb, h, "level", mrb_fixnum_value(d->level));
    return h;
  }
  case MD_BLOCK_CODE: {
    MD_BLOCK_CODE_DETAIL *d = (MD_BLOCK_CODE_DETAIL *)detail;
    hset(mrb, h, "info", attr_str(mrb, &d->info));
    hset(mrb, h, "lang", attr_str(mrb, &d->lang));
    hset(mrb, h, "fence", char_str(mrb, d->fence_char));
    return h;
  }
  case MD_BLOCK_TABLE: {
    MD_BLOCK_TABLE_DETAIL *d = (MD_BLOCK_TABLE_DETAIL *)detail;
    hset(mrb, h, "col_count", mrb_fixnum_value(d->col_count));
    hset(mrb, h, "head_row_count", mrb_fixnum_value(d->head_row_count));
    hset(mrb, h, "body_row_count", mrb_fixnum_value(d->body_row_count));
    return h;
  }
  case MD_BLOCK_TH:
  case MD_BLOCK_TD: {
    MD_BLOCK_TD_DETAIL *d = (MD_BLOCK_TD_DETAIL *)detail;
    static const char *names[] = {NULL, "left", "center", "right"};
    hset(mrb, h, "align", names[d->align] ? mrb_symbol_value(mrb_intern_cstr(mrb, names[d->align])) : mrb_nil_value());
    return h;
  }
  case MD_BLOCK_ADMONITION: {
    MD_BLOCK_ADMONITION_DETAIL *d = (MD_BLOCK_ADMONITION_DETAIL *)detail;
    hset(mrb, h, "type", attr_str(mrb, &d->type));
    return h;
  }
  case MD_BLOCK_FOOTNOTE_DEF: {
    MD_BLOCK_FOOTNOTE_DEF_DETAIL *d = (MD_BLOCK_FOOTNOTE_DEF_DETAIL *)detail;
    hset(mrb, h, "id", mrb_fixnum_value(d->id));
    hset(mrb, h, "ref_count", mrb_fixnum_value(d->ref_count));
    hset(mrb, h, "label", attr_str(mrb, &d->label));
    return h;
  }
  case MD_BLOCK_BLANK: {
    MD_BLOCK_BLANK_DETAIL *d = (MD_BLOCK_BLANK_DETAIL *)detail;
    hset(mrb, h, "lines", mrb_fixnum_value(d->line_count));
    return h;
  }
  default:
    return mrb_nil_value();
  }
}

static mrb_value
span_detail(mrb_state *mrb, MD_SPANTYPE type, void *detail)
{
  mrb_value h = mrb_hash_new(mrb);
  switch (type) {
  case MD_SPAN_A: {
    MD_SPAN_A_DETAIL *d = (MD_SPAN_A_DETAIL *)detail;
    hset(mrb, h, "href", attr_str(mrb, &d->href));
    hset(mrb, h, "title", attr_str(mrb, &d->title));
    hset(mrb, h, "autolink", mrb_bool_value(d->is_autolink));
    return h;
  }
  case MD_SPAN_IMG: {
    MD_SPAN_IMG_DETAIL *d = (MD_SPAN_IMG_DETAIL *)detail;
    hset(mrb, h, "src", attr_str(mrb, &d->src));
    hset(mrb, h, "title", attr_str(mrb, &d->title));
    return h;
  }
  case MD_SPAN_WIKILINK: {
    MD_SPAN_WIKILINK_DETAIL *d = (MD_SPAN_WIKILINK_DETAIL *)detail;
    hset(mrb, h, "target", attr_str(mrb, &d->target));
    return h;
  }
  case MD_SPAN_FOOTNOTE_REF: {
    MD_SPAN_FOOTNOTE_REF_DETAIL *d = (MD_SPAN_FOOTNOTE_REF_DETAIL *)detail;
    hset(mrb, h, "id", mrb_fixnum_value(d->id));
    hset(mrb, h, "ref_id", mrb_fixnum_value(d->ref_id));
    hset(mrb, h, "label", attr_str(mrb, &d->label));
    return h;
  }
  default:
    return mrb_nil_value();
  }
}

static void
push(events_ctx *ctx, int kind, int type, mrb_value extra, mrb_bool with_extra)
{
  mrb_state *mrb = ctx->mrb;
  int ai = mrb_gc_arena_save(mrb);
  mrb_value ev = mrb_ary_new_capa(mrb, 3);
  mrb_ary_push(mrb, ev, mrb_fixnum_value(kind));
  mrb_ary_push(mrb, ev, mrb_fixnum_value(type));
  if (with_extra) mrb_ary_push(mrb, ev, extra);
  mrb_ary_push(mrb, ctx->events, ev);
  mrb_gc_arena_restore(mrb, ai);
}

static int
on_enter_block(MD_BLOCKTYPE type, void *detail, void *userdata)
{
  events_ctx *ctx = (events_ctx *)userdata;
  int ai = mrb_gc_arena_save(ctx->mrb);
  push(ctx, EV_ENTER_BLOCK, type, block_detail(ctx->mrb, type, detail), TRUE);
  mrb_gc_arena_restore(ctx->mrb, ai);
  return 0;
}

static int
on_leave_block(MD_BLOCKTYPE type, void *detail, void *userdata)
{
  push((events_ctx *)userdata, EV_LEAVE_BLOCK, type, mrb_nil_value(), FALSE);
  return 0;
}

static int
on_enter_span(MD_SPANTYPE type, void *detail, void *userdata)
{
  events_ctx *ctx = (events_ctx *)userdata;
  int ai = mrb_gc_arena_save(ctx->mrb);
  push(ctx, EV_ENTER_SPAN, type, span_detail(ctx->mrb, type, detail), TRUE);
  mrb_gc_arena_restore(ctx->mrb, ai);
  return 0;
}

static int
on_leave_span(MD_SPANTYPE type, void *detail, void *userdata)
{
  push((events_ctx *)userdata, EV_LEAVE_SPAN, type, mrb_nil_value(), FALSE);
  return 0;
}

static int
on_text(MD_TEXTTYPE type, const MD_CHAR *text, MD_SIZE size, void *userdata)
{
  events_ctx *ctx = (events_ctx *)userdata;
  int ai = mrb_gc_arena_save(ctx->mrb);
  push(ctx, EV_TEXT, type, mrb_str_new(ctx->mrb, text, size), TRUE);
  mrb_gc_arena_restore(ctx->mrb, ai);
  return 0;
}

static void
check_args(mrb_state *mrb, mrb_value text, mrb_int flags, mrb_int html_flags)
{
  if (flags < 0 || (uint64_t)flags > UINT_MAX || html_flags < 0 || (uint64_t)html_flags > UINT_MAX) {
    mrb_raise(mrb, E_ARGUMENT_ERROR, "flags out of range");
  }
  if ((uint64_t)RSTRING_LEN(text) > UINT_MAX) {
    mrb_raise(mrb, E_ARGUMENT_ERROR, "text too long for md4c");
  }
}

static mrb_value
mrb_md4c_s_events(mrb_state *mrb, mrb_value klass)
{
  mrb_value text;
  mrb_int flags = MD_DIALECT_GITHUB;
  mrb_get_args(mrb, "S|i", &text, &flags);
  check_args(mrb, text, flags, 0);

  events_ctx ctx;
  ctx.mrb = mrb;
  ctx.events = mrb_ary_new(mrb);

  MD_PARSER parser;
  memset(&parser, 0, sizeof(parser));
  parser.flags = (unsigned)flags;
  parser.enter_block = on_enter_block;
  parser.leave_block = on_leave_block;
  parser.enter_span = on_enter_span;
  parser.leave_span = on_leave_span;
  parser.text = on_text;

  if (md_parse(RSTRING_PTR(text), (MD_SIZE)RSTRING_LEN(text), &parser, &ctx) != 0) {
    mrb_raise(mrb, E_RUNTIME_ERROR, "md4c failed to parse");
  }
  return ctx.events;
}

typedef struct {
  mrb_state *mrb;
  mrb_value out;
} html_ctx;

static void
on_html_output(const MD_CHAR *text, MD_SIZE size, void *userdata)
{
  html_ctx *ctx = (html_ctx *)userdata;
  mrb_str_cat(ctx->mrb, ctx->out, text, size);
}

static mrb_value
mrb_md4c_s_to_html(mrb_state *mrb, mrb_value klass)
{
  mrb_value text;
  mrb_int flags = MD_DIALECT_GITHUB;
  mrb_int html_flags = 0;
  mrb_get_args(mrb, "S|ii", &text, &flags, &html_flags);
  check_args(mrb, text, flags, html_flags);

  html_ctx ctx;
  ctx.mrb = mrb;
  ctx.out = mrb_str_new_capa(mrb, RSTRING_LEN(text) + RSTRING_LEN(text) / 4);

  if (md_html(RSTRING_PTR(text), (MD_SIZE)RSTRING_LEN(text), on_html_output, &ctx,
              (unsigned)flags, (unsigned)html_flags) != 0) {
    mrb_raise(mrb, E_RUNTIME_ERROR, "md4c failed to render");
  }
  return ctx.out;
}

#define DEF(name, value) mrb_define_const(mrb, mod, name, mrb_fixnum_value(value))

void
mrb_picoruby_md4c_gem_init(mrb_state *mrb)
{
  struct RClass *mod = mrb_define_module(mrb, "Md4c");
  mrb_define_class_method(mrb, mod, "events", mrb_md4c_s_events, MRB_ARGS_ARG(1, 1));
  mrb_define_class_method(mrb, mod, "to_html", mrb_md4c_s_to_html, MRB_ARGS_ARG(1, 2));

  DEF("FLAG_COLLAPSEWHITESPACE", MD_FLAG_COLLAPSEWHITESPACE);
  DEF("FLAG_PERMISSIVEATXHEADERS", MD_FLAG_PERMISSIVEATXHEADERS);
  DEF("FLAG_PERMISSIVEURLAUTOLINKS", MD_FLAG_PERMISSIVEURLAUTOLINKS);
  DEF("FLAG_PERMISSIVEEMAILAUTOLINKS", MD_FLAG_PERMISSIVEEMAILAUTOLINKS);
  DEF("FLAG_NOINDENTEDCODEBLOCKS", MD_FLAG_NOINDENTEDCODEBLOCKS);
  DEF("FLAG_NOHTMLBLOCKS", MD_FLAG_NOHTMLBLOCKS);
  DEF("FLAG_NOHTMLSPANS", MD_FLAG_NOHTMLSPANS);
  DEF("FLAG_TABLES", MD_FLAG_TABLES);
  DEF("FLAG_STRIKETHROUGH", MD_FLAG_STRIKETHROUGH);
  DEF("FLAG_PERMISSIVEWWWAUTOLINKS", MD_FLAG_PERMISSIVEWWWAUTOLINKS);
  DEF("FLAG_TASKLISTS", MD_FLAG_TASKLISTS);
  DEF("FLAG_LATEXMATHSPANS", MD_FLAG_LATEXMATHSPANS);
  DEF("FLAG_WIKILINKS", MD_FLAG_WIKILINKS);
  DEF("FLAG_UNDERLINE", MD_FLAG_UNDERLINE);
  DEF("FLAG_HARD_SOFT_BREAKS", MD_FLAG_HARD_SOFT_BREAKS);
  DEF("FLAG_SPOILERS", MD_FLAG_SPOILERS);
  DEF("FLAG_SUPERSCRIPTS", MD_FLAG_SUPERSCRIPTS);
  DEF("FLAG_SUBSCRIPTS", MD_FLAG_SUBSCRIPTS);
  DEF("FLAG_ADMONITIONS", MD_FLAG_ADMONITIONS);
  DEF("FLAG_FOOTNOTES", MD_FLAG_FOOTNOTES);
  DEF("FLAG_HIGHLIGHT", MD_FLAG_HIGHLIGHT);
  DEF("FLAG_PRESERVEBLANKLINES", MD_FLAG_PRESERVEBLANKLINES);
  DEF("FLAG_INSERT", MD_FLAG_INSERT);
  DEF("FLAG_PERMISSIVEAUTOLINKS", MD_FLAG_PERMISSIVEAUTOLINKS);
  DEF("FLAG_NOHTML", MD_FLAG_NOHTML);
  DEF("DIALECT_COMMONMARK", MD_DIALECT_COMMONMARK);
  DEF("DIALECT_GITHUB", MD_DIALECT_GITHUB);

  DEF("HTML_FLAG_VERBATIM_ENTITIES", MD_HTML_FLAG_VERBATIM_ENTITIES);
  DEF("HTML_FLAG_SKIP_UTF8_BOM", MD_HTML_FLAG_SKIP_UTF8_BOM);
  DEF("HTML_FLAG_XHTML", MD_HTML_FLAG_XHTML);

  DEF("ENTER_BLOCK", EV_ENTER_BLOCK);
  DEF("LEAVE_BLOCK", EV_LEAVE_BLOCK);
  DEF("ENTER_SPAN", EV_ENTER_SPAN);
  DEF("LEAVE_SPAN", EV_LEAVE_SPAN);
  DEF("TEXT", EV_TEXT);

  DEF("BLOCK_DOC", MD_BLOCK_DOC);
  DEF("BLOCK_QUOTE", MD_BLOCK_QUOTE);
  DEF("BLOCK_UL", MD_BLOCK_UL);
  DEF("BLOCK_OL", MD_BLOCK_OL);
  DEF("BLOCK_LI", MD_BLOCK_LI);
  DEF("BLOCK_HR", MD_BLOCK_HR);
  DEF("BLOCK_H", MD_BLOCK_H);
  DEF("BLOCK_CODE", MD_BLOCK_CODE);
  DEF("BLOCK_HTML", MD_BLOCK_HTML);
  DEF("BLOCK_P", MD_BLOCK_P);
  DEF("BLOCK_TABLE", MD_BLOCK_TABLE);
  DEF("BLOCK_THEAD", MD_BLOCK_THEAD);
  DEF("BLOCK_TBODY", MD_BLOCK_TBODY);
  DEF("BLOCK_TR", MD_BLOCK_TR);
  DEF("BLOCK_TH", MD_BLOCK_TH);
  DEF("BLOCK_TD", MD_BLOCK_TD);
  DEF("BLOCK_FOOTNOTE_DEF_SECTION", MD_BLOCK_FOOTNOTE_DEF_SECTION);
  DEF("BLOCK_FOOTNOTE_DEF", MD_BLOCK_FOOTNOTE_DEF);
  DEF("BLOCK_ADMONITION", MD_BLOCK_ADMONITION);
  DEF("BLOCK_BLANK", MD_BLOCK_BLANK);

  DEF("SPAN_EM", MD_SPAN_EM);
  DEF("SPAN_STRONG", MD_SPAN_STRONG);
  DEF("SPAN_A", MD_SPAN_A);
  DEF("SPAN_IMG", MD_SPAN_IMG);
  DEF("SPAN_CODE", MD_SPAN_CODE);
  DEF("SPAN_INS", MD_SPAN_INS);
  DEF("SPAN_DEL", MD_SPAN_DEL);
  DEF("SPAN_LATEXMATH", MD_SPAN_LATEXMATH);
  DEF("SPAN_LATEXMATH_DISPLAY", MD_SPAN_LATEXMATH_DISPLAY);
  DEF("SPAN_WIKILINK", MD_SPAN_WIKILINK);
  DEF("SPAN_U", MD_SPAN_U);
  DEF("SPAN_SPOILER", MD_SPAN_SPOILER);
  DEF("SPAN_SUPERSCRIPT", MD_SPAN_SUPERSCRIPT);
  DEF("SPAN_SUBSCRIPT", MD_SPAN_SUBSCRIPT);
  DEF("SPAN_FOOTNOTE_REF", MD_SPAN_FOOTNOTE_REF);
  DEF("SPAN_MARK", MD_SPAN_MARK);

  DEF("TEXT_NORMAL", MD_TEXT_NORMAL);
  DEF("TEXT_NULLCHAR", MD_TEXT_NULLCHAR);
  DEF("TEXT_BR", MD_TEXT_BR);
  DEF("TEXT_SOFTBR", MD_TEXT_SOFTBR);
  DEF("TEXT_ENTITY", MD_TEXT_ENTITY);
  DEF("TEXT_CODE", MD_TEXT_CODE);
  DEF("TEXT_HTML", MD_TEXT_HTML);
  DEF("TEXT_LATEXMATH", MD_TEXT_LATEXMATH);
}

void
mrb_picoruby_md4c_gem_final(mrb_state *mrb)
{
}
