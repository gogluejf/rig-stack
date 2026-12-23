"""Wire Muse's input embeddings to the existing quantized-embedding loader."""
from pathlib import Path
import importlib.util

root = Path(importlib.util.find_spec("vllm").submodule_search_locations[0]).parent
path = root / "vllm/model_executor/models/muse_glimmer.py"
text = path.read_text()
old = '''        self.embed_tokens = VocabParallelEmbedding(
            config.vocab_size,
            config.hidden_size,
        )
'''
new = '''        self.embed_tokens = VocabParallelEmbedding(
            config.vocab_size,
            config.hidden_size,
            quant_config=quant_config,
            prefix=maybe_prefix(prefix, "embed_tokens"),
        )
'''
if new in text:
    assert text.count(new) == 1
else:
    assert text.count(old) == 1, "Unexpected Muse embedding constructor"
    path.write_text(text.replace(old, new))
