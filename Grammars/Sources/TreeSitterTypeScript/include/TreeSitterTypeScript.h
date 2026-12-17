#ifndef TREE_SITTER_TREESITTERTYPESCRIPT_H_
#define TREE_SITTER_TREESITTERTYPESCRIPT_H_

typedef struct TSLanguage TSLanguage;

#ifdef __cplusplus
extern "C" {
#endif

const TSLanguage *tree_sitter_typescript(void);
const TSLanguage *tree_sitter_tsx(void);

#ifdef __cplusplus
}
#endif

#endif
