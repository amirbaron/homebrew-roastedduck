require "shellwords"

class Roastedduck < Formula
  desc "Analytical SQL engine in Rust with bundled DuckDB-compatible extensions"
  homepage "https://amirbaron.github.io/roastedDuck/"
  version "2.0.1"
  license "MIT"

  bottle do
    root_url "https://github.com/amirbaron/homebrew-roastedduck/releases/download/v2.0.1"
    sha256 cellar: :any_skip_relocation, arm64_linux:  "e9979d357e031b0c59bcdd288f4f5277c8464bd562725b19fbd4fae0d1b4881c"
    sha256 cellar: :any_skip_relocation, arm64_tahoe:  "f488e3bad274783475f495c8266564e4b7718a5a318522ac7c3abd677d793e3f"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "739f031811b0efc6b1ed9fef334b15de20a94ff4652c86e3c82fcab37425421b"
  end

  on_macos do
    depends_on arch: :arm64
    depends_on macos: :big_sur
    url "https://github.com/amirbaron/roastedDuck/releases/download/v2.0.1/roastedduck-2.0.1-macos-arm64.tar.gz"
    sha256 "2bd89057797aac6e0a96429ac92a5ae6f3463bb7133b9486007cb440dfe64a51"
  end

  on_linux do
    on_arm do
      url "https://github.com/amirbaron/roastedDuck/releases/download/v2.0.1/roastedduck-2.0.1-linux-arm64.tar.gz"
      sha256 "98578f7fa6670a9c66320f89644dcd79e01461095510cccc0520ed3d2b972ad2"
    end
    on_intel do
      url "https://github.com/amirbaron/roastedDuck/releases/download/v2.0.1/roastedduck-2.0.1-linux-amd64.tar.gz"
      sha256 "897619e64502ff08a526d59b5532cc3374c4c1567e7e6eb3710c384f8d95fb83"
    end
  end

  def install
    bin.install "bin/roastedDuck" => "roastedduck"
    bin.install_symlink "roastedduck" => "roastedDuck" unless (bin/"roastedDuck").exist?
    pkgshare.install "notices", "LICENSE", "THIRD_PARTY_NOTICES.md"
  end

  def caveats
    <<~EOS
      httpfs, aws, azure, icu, postgres_scanner, fts, vss, excel, avro and quack are bundled.
      Load them by name, for example LOAD httpfs; or LOAD postgres;.
      This preview targets DuckDB 2.0.1. It is independently maintained.
    EOS
  end

  test do
    sql = <<~SQL
      SET custom_extension_repository='http://127.0.0.1:1';
      SET extension_directory='#{testpath}/extensions';
      INSTALL fts;
      INSTALL vss;
      LOAD fts;
      LOAD vss;
      CREATE TABLE docs(id INTEGER, body VARCHAR);
      INSERT INTO docs VALUES (1,'red fox'),(2,'blue bird');
      PRAGMA create_fts_index('docs','id','body');
      SELECT CASE WHEN count(*)=1 THEN 'fts-ok' ELSE error('FTS failure') END FROM docs WHERE fts_main_docs.match_bm25(id,'fox') IS NOT NULL;
      CREATE TABLE vectors(id INTEGER,v FLOAT[3]);
      INSERT INTO vectors VALUES (1,[1,0,0]),(2,[0,1,0]);
      CREATE INDEX h ON vectors USING HNSW(v);
      SELECT CASE WHEN id=1 THEN 'vss-ok' ELSE error('VSS failure') END FROM (SELECT id FROM vectors ORDER BY array_distance(v,[1,0,0]::FLOAT[3]) LIMIT 1);
      EXPLAIN SELECT id FROM vectors ORDER BY array_distance(v,[1,0,0]::FLOAT[3]) LIMIT 1;
      INSTALL avro;
      LOAD avro;
      COPY (SELECT 42 AS value) TO '#{testpath}/smoke.avro' (FORMAT AVRO);
      SELECT CASE WHEN value=42 THEN 'avro-ok' ELSE error('Avro failure') END FROM read_avro('#{testpath}/smoke.avro');
      INSTALL httpfs;
      LOAD httpfs;
      LOAD aws;
      LOAD azure;
      LOAD icu;
      LOAD postgres_scanner;
      LOAD quack;
      INSTALL excel;
      LOAD excel;
      COPY (SELECT 42 AS id) TO 'brew-test.xlsx' (FORMAT XLSX, HEADER true);
      SELECT CASE WHEN max(id)=42 AND count(*)=1 AND excel_text(1234.5, '#,##0.00')='1,234.50'
        THEN 'excel-ok' ELSE error('Excel failure') END FROM 'brew-test.xlsx';
      SELECT CASE WHEN count(*)=6 THEN 'extensions-ok' ELSE error('extension load failure') END FROM duckdb_extensions() WHERE loaded AND extension_name IN ('httpfs','aws','azure','icu','postgres_scanner','quack');
      SELECT CASE WHEN 'a' COLLATE en < 'B' AND (TIMESTAMPTZ '2024-01-01 00:00:00+00' AT TIME ZONE 'Asia/Tokyo')::VARCHAR = '2024-01-01 09:00:00' THEN 'icu-ok' ELSE error('ICU failure') END;
      CREATE SECRET brew_s3 (TYPE s3, KEY_ID 'test', SECRET 'test', REGION 'eu-west-1');
      SELECT CASE WHEN count(*)=1 THEN 'secret-ok' ELSE error('secret failure') END FROM duckdb_secrets() WHERE name='brew_s3' AND type='s3';
      SELECT CASE WHEN count(*)>0 THEN 'postgres-ok' ELSE error('postgres failure') END FROM duckdb_functions() WHERE function_name='postgres_query';
    SQL
    output = pipe_output("#{bin}/roastedduck".shellescape + " -batch -bail -init /dev/null :memory:", sql, 0)
    assert_match "fts-ok", output
    assert_match "vss-ok", output
    assert_match "avro-ok", output
    assert_match "Hnsw Index Scan", output
    assert_match "extensions-ok", output
    assert_match "icu-ok", output
    assert_match "secret-ok", output
    assert_match "postgres-ok", output
    assert_match "excel-ok", output
  end
end
