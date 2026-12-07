CORPUS := $(shell pwd)/corpus.json
export

WIKI_SRC = "https://www.dropbox.com/s/wwnfnu441w1ec9p/wiki-articles.json.bz2"

COMMANDS ?=  TOP_10 TOP_100 TOP_1000 COUNT TOP_100_FILTER_1% TOP_100_FILTER_5% TOP_100_FILTER_20% TOP_100_FILTER_80% COUNT_FILTER_1% COUNT_FILTER_5% COUNT_FILTER_20% COUNT_FILTER_80%

# ENGINES ?= tantivy-0.13 lucene-8.4.0 pisa-0.8.2 rucene-0.1 bleve-0.8.0-scorch rucene-0.1 tantivy-0.11 tantivy-0.14 tantivy-0.15 tantivy-0.16 tantivy-0.17 tantivy-0.18 tantivy-0.19
# ENGINES ?= tantivy-0.16 lucene-8.10.1 pisa-0.8.2 bleve-0.8.0-scorch bluge-0.2.2 rucene-0.1
# ENGINES ?= tantivy-0.16 tantivy-0.17 tantivy-0.18 tantivy-0.19
# ENGINES ?= tantivy-0.22 tantivy-0.24 tantivy-0.25 lucene-10.4.0 lucene-10.4.0-bp
#ENGINES ?= turbopuffer
#ENGINES ?= tantivy-0.26 lucene-10.4.0
ENGINES ?= turbopuffer tantivy-0.26 lucene-10.4.0
PORT ?= 8080
THROUGHPUT_ARGS ?=

NOW = $(shell date +%Y-%m-%dT%H-%M-%S)

.PHONY: throughput prepare-report

help:
	@grep '^[^#[:space:]].*:' Makefile

all: index

corpus:
	@echo "--- Downloading $(WIKI_SRC) ---"
	@curl -# -L "$(WIKI_SRC)" | bunzip2 -c | python3 corpus_transform.py > $(CORPUS)

clean:
	@echo "--- Cleaning directories ---"
	@rm -fr results
	@for engine in $(ENGINES); do cd ${shell pwd}/engines/$$engine && make clean ; done

index:
	@echo "--- Indexing corpus ---"
	@for engine in $(ENGINES); do cd ${shell pwd}/engines/$$engine && make index ; done

bench:
	@echo "--- Benchmarking ---"
	@rm -f throughput-results.json
	@rm -fr results
	@mkdir results
	@python3 src/client.py queries.txt $(ENGINES)

throughput:
	@python3 src/throughput.py $(ENGINES) $(THROUGHPUT_ARGS)

compile:
	@echo "--- Compiling binaries ---"
	@for engine in $(ENGINES); do cd ${shell pwd}/engines/$$engine && make compile ; done

prepare-report:
	@cp results.json web/build/results.json
	@rm -f web/build/throughput-results.json
	@if [ -f throughput-results.json ]; then cp throughput-results.json web/build/; fi

serve: prepare-report
	@echo "--- Serving results ---"
	@cd web/build && python3 -m http.server $(PORT)

publish: prepare-report
	@echo "--- Publishing results ---"
	@mkdir -p build
	@cp -R web/build build/$(NOW)
	@git fetch origin gh-pages
	@git checkout .
	@git checkout gh-pages
	@python3 make_html_index.py
	@git add build
	@git commit -m "Publish results for $(NOW)"
	@git push
