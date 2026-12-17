#ifndef TREE_SITTER_TREESITTERGO_H_
#define TREE_SITTER_TREESITTERGO_H_

typedef struct TSLanguage TSLanguage;

#ifdef __cplusplus
extern "C" {
#endif

const TSLanguage *tree_sitter_go(void);

#ifdef __cplusplus
}
#endif

#endif
