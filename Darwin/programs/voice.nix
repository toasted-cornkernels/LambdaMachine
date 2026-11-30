# Local speech-to-text server (whisper.cpp) for the voice interface, and local
# language models (llama.cpp) that turn free phrasing into existing commands.
# Import only from personal Macs. The config file written here is the
# switch the Emacs / Hammerspoon clients look for; without it they do nothing.
# Everything runs on 127.0.0.1. Models are fetched once at build time from a
# pinned revision and verified by hash.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.voice;

  modelRev = "5359861c739e955e79d9a303bcbc70fb988958b1";
  modelHashes = {
    "large-v3-turbo" = "1fc70f774d38eb169993ac391eea357ef47c88757ef72ee5943879b7e8e2bc69";
    "large-v3-turbo-q5_0" = "394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2";
    "large-v3-turbo-q8_0" = "317eb69c11673c9de1e1f0d459b253999804ec71ac4c23c17ecf5fbe24e259a1";
  };
  model = pkgs.fetchurl {
    name = "ggml-${cfg.model}.bin";
    url = "https://huggingface.co/ggerganov/whisper.cpp/resolve/${modelRev}/ggml-${cfg.model}.bin";
    sha256 = modelHashes.${cfg.model};
  };

  # A small model listens to the last few seconds while dictating, for "stop /
  # pause / resume dictation": ~0.3 s a check on the iMac's CPU.
  listenerModel = pkgs.fetchurl {
    name = "ggml-small-q5_1.bin";
    url = "https://huggingface.co/ggerganov/whisper.cpp/resolve/${modelRev}/ggml-small-q5_1.bin";
    sha256 = "ae85e4a935d7a567bd102fe55afc16bb595bdb618e11b2fc7591bc08120411bb";
  };
  # Voice hints hear a short command once it's over, so they can wait a bit
  # longer for a model that tells Korean and Japanese apart better: ~2 s a
  # command on the iMac's CPU, against the listener's ~1 s.
  hintsModel = pkgs.fetchurl {
    name = "ggml-medium-q5_0.bin";
    url = "https://huggingface.co/ggerganov/whisper.cpp/resolve/${modelRev}/ggml-medium-q5_0.bin";
    sha256 = "19fea4b380c3a618ec4723c3eef2eb785ffba0d0538cf43f8f235e7b3b34220f";
  };
  vadModel = pkgs.fetchurl {
    name = "ggml-silero-v5.1.2.bin";
    url = "https://huggingface.co/ggml-org/whisper-vad/resolve/9ffd54a1e1ee413ddf265af9913beaf518d1639b/ggml-silero-v5.1.2.bin";
    sha256 = "29940d98d42b91fbd05ce489f3ecf7c72f0a42f027e4875919a28fb4c04ea2cf";
  };

  # US-developed models only.  Chosen by benchmark on the iMac: 24 en/ko/ja
  # requests to map to commands, 20 dictations to repair.
  #
  # Commands: Gemma 4 E4B picked as well as Qwen3-4B did (20/24), ~1.3x
  # slower (~13 s a request uncached on CPU, ~47 tokens/s reading the long
  # shortlist prompts).  Granite 4.2 3B (14/24) keeps thinking even when told
  # not to; Nemotron 3 Nano 4B scored 18/24, slower.  EmbeddingGemma ranks
  # the commands for it.
  llmModels = {
    chat = pkgs.fetchurl {
      name = "gemma-4-E4B-it-Q4_K_M.gguf";
      url = "https://huggingface.co/unsloth/gemma-4-E4B-it-GGUF/resolve/bfc15c382204943c3a8fff0c750b94ae2364d7a3/gemma-4-E4B-it-Q4_K_M.gguf";
      sha256 = "85a896a047553e842f25297ee5b031d64ff30147d9c4af17b1e4b394cd1fab87";
    };
    # Apple Silicon: the MoE (~4B parameters active a token) carries out
    # spoken edits best, 17/20 (Qwen3-30B-A3B: 18/20).  ~17 GB of memory.
    # gpt-oss-20b scored 13/20 and has to reason first.
    repair = pkgs.fetchurl {
      name = "gemma-4-26B-A4B-it-UD-Q4_K_XL.gguf";
      url = "https://huggingface.co/unsloth/gemma-4-26B-A4B-it-GGUF/resolve/c099eb48e663fd284577b04978a94ffccb261841/gemma-4-26B-A4B-it-UD-Q4_K_XL.gguf";
      sha256 = "ef728c8e0c337fd1067b947af006e38a9ef2419e56feced4fd29b4bf0636e30c";
    };
    # The iMac's 8 GB GPU holds this whole (6.4 GB): 15/20 repairs in ~13 s.
    # Gemma 4 E4B there is faster (~4 s) but worse (13/20), Granite 4.2 8B
    # 14/20 in ~6 s, failing Korean and Japanese edits; the 26B above, split
    # with the CPU, 17/20 in ~17 s.  (Qwen3-8B was 17/20 in ~4 s.)
    repairVulkan = pkgs.fetchurl {
      name = "gemma-4-12b-it-IQ4_XS.gguf";
      url = "https://huggingface.co/unsloth/gemma-4-12B-it-GGUF/resolve/fc034cfff751157913579611efad8462ac1be606/gemma-4-12b-it-IQ4_XS.gguf";
      sha256 = "b0037d0e0de0290177045ca214b2a0fb1079d18bde57842b3ca32f5b0cd76774";
    };
    embeddings = pkgs.fetchurl {
      name = "embeddinggemma-300M-Q8_0.gguf";
      url = "https://huggingface.co/ggml-org/embeddinggemma-300M-GGUF/resolve/0f741b5a6585bd53aeb15cd1372c56f2a0f65e12/embeddinggemma-300M-Q8_0.gguf";
      sha256 = "b5ce9d77a3fc4b3b39ccb5643c36777911cc4eb46a66962eadfa3f5f60490d63";
    };
  };

  isAppleSilicon = pkgs.stdenv.hostPlatform.isAarch64;
  logDir = "${config.home.homeDirectory}/Library/Logs";
  logFile = "${logDir}/whisper-server.log";

  # A whisper server for short utterances: a short audio context, and Silero
  # VAD so silence and noise transcribe as nothing rather than as the phrases
  # its prompt primes it with.
  shortAgent = name: port: model: threads: {
    enable = true;
    config = {
      ProgramArguments = [
        "${pkgs.whisper-cpp}/bin/whisper-server"
        "--host"
        "127.0.0.1"
        "--port"
        (toString port)
        "--model"
        "${model}"
        "--threads"
        (toString threads)
        "--language"
        "auto"
        "--audio-ctx"
        "256"
        "--vad"
        "--vad-model"
        "${vadModel}"
        "--public"
        "/var/empty"
      ]
      ++ lib.optional (!cfg.useGpu) "--no-gpu";
      RunAtLoad = true;
      KeepAlive = true;
      ProcessType = "Interactive";
      StandardOutPath = "${logDir}/${name}.log";
      StandardErrorPath = "${logDir}/${name}.log";
    };
  };

  llamaAgent = name: port: extraArgs: llamaAgentWith pkgs.llama-cpp cfg.useGpu name port extraArgs;

  # Gemma 4 thinks out loud by default; answers here are JSON only.
  noThinking = [
    "--chat-template-kwargs"
    (builtins.toJSON { enable_thinking = false; })
  ];

  # Metal can't drive the Intel iMac's AMD GPU, but Vulkan (through MoltenVK)
  # can: ~42 tokens/s generating against the CPU's ~6, though no faster at
  # reading a prompt (~50 tokens/s either way).
  llamaVulkan = pkgs.llama-cpp.override { vulkanSupport = true; };

  llamaAgentWith = package: gpu: name: port: extraArgs: {
    enable = true;
    config = {
      ProgramArguments = [
        "${package}/bin/llama-server"
        "--host"
        "127.0.0.1"
        "--port"
        (toString port)
        "--threads"
        (toString cfg.threads)
        "--parallel"
        "1"
        "--no-webui"
        "--n-gpu-layers"
        (if gpu then "99" else "0")
      ]
      ++ extraArgs;
      RunAtLoad = true;
      KeepAlive = true;
      ProcessType = "Interactive";
      StandardOutPath = "${logDir}/${name}.log";
      StandardErrorPath = "${logDir}/${name}.log";
    };
  };
in
{
  options.voice = {
    model = lib.mkOption {
      type = lib.types.enum (builtins.attrNames modelHashes);
      # Intel iMac: CPU only, quantized. Apple Silicon: Metal, full precision.
      default = if isAppleSilicon then "large-v3-turbo" else "large-v3-turbo-q5_0";
    };
    useGpu = lib.mkOption {
      type = lib.types.bool;
      # The AMD GPU's Metal path produces garbage with whisper.cpp; Apple GPUs are fine.
      default = isAppleSilicon;
    };
    threads = lib.mkOption {
      type = lib.types.int;
      default = if isAppleSilicon then 8 else 10;
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 8178;
    };
    languages = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "en"
        "ko"
        "ja"
      ];
    };
    listener = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Listen for spoken stop / pause / resume while dictating.";
      };
      port = lib.mkOption {
        type = lib.types.port;
        default = 8181;
      };
    };
    hints = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Hear voice hints' commands with a larger model than the listener.";
      };
      port = lib.mkOption {
        type = lib.types.port;
        default = 8182;
      };
    };
    llm = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Run local models that map free phrasing to existing commands.";
      };
      chatPort = lib.mkOption {
        type = lib.types.port;
        default = 8179;
      };
      embeddingsPort = lib.mkOption {
        type = lib.types.port;
        default = 8180;
      };
      repair = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Repair dictated text with a larger model than the chat one.";
        };
        port = lib.mkOption {
          type = lib.types.port;
          default = 8183;
        };
        vulkan = lib.mkOption {
          type = lib.types.bool;
          # The Intel iMac: its AMD GPU through Vulkan, with a model that fits it.
          default = !isAppleSilicon;
          description = "Run the repair model on a non-Apple GPU through Vulkan, as Gemma 4 12B (~7 GB of video memory).";
        };
      };
    };
    vocabulary = lib.mkOption {
      type = lib.types.attrsOf (lib.types.listOf lib.types.str);
      description = "Words whisper should expect, by language; sent as its prompt.";
      default = {
        en = [
          "Emacs"
          "ELisp"
          "Nix"
          "nix-darwin"
          "Hammerspoon"
          "Fennel"
          "agent-shell"
          "Magit"
          "evil"
          "whisper.cpp"
          "CodeQL"
        ];
      };
    };
  };

  config = {
    home.packages = [ pkgs.whisper-cpp ];

    launchd.agents.llama-chat = lib.mkIf cfg.llm.enable (
      llamaAgent "llama-chat" cfg.llm.chatPort (
        [
          "--model"
          "${llmModels.chat}"
          "--ctx-size"
          "4096"
        ]
        ++ noThinking
      )
    );

    launchd.agents.llama-repair = lib.mkIf (cfg.llm.enable && cfg.llm.repair.enable) (
      if cfg.llm.repair.vulkan then
        llamaAgentWith llamaVulkan true "llama-repair" cfg.llm.repair.port (
          [
            "--model"
            "${llmModels.repairVulkan}"
            "--ctx-size"
            "8192"
            # Flash attention comes out garbled on the AMD GPU through MoltenVK.
            "--flash-attn"
            "off"
            # Copying each prompt's state back to RAM takes ~9 s through MoltenVK.
            "--cache-ram"
            "0"
          ]
          ++ noThinking
        )
      else
        llamaAgent "llama-repair" cfg.llm.repair.port (
          [
            "--model"
            "${llmModels.repair}"
            # A paragraph or two in, the same back with edits.
            "--ctx-size"
            "8192"
          ]
          ++ noThinking
        )
    );

    launchd.agents.llama-embeddings = lib.mkIf cfg.llm.enable (
      llamaAgent "llama-embeddings" cfg.llm.embeddingsPort [
        "--model"
        "${llmModels.embeddings}"
        "--embedding"
        # A batch of command descriptions goes through in one pass.
        "--ctx-size"
        "8192"
        "--batch-size"
        "8192"
        "--ubatch-size"
        "8192"
      ]
    );

    launchd.agents.whisper-server = {
      enable = true;
      config = {
        ProgramArguments = [
          "${pkgs.whisper-cpp}/bin/whisper-server"
          "--host"
          "127.0.0.1"
          "--port"
          (toString cfg.port)
          "--model"
          "${model}"
          "--threads"
          (toString cfg.threads)
          "--language"
          "auto"
          "--public"
          "/var/empty"
        ]
        ++ lib.optional (!cfg.useGpu) "--no-gpu";
        RunAtLoad = true;
        KeepAlive = true;
        ProcessType = "Interactive";
        StandardOutPath = logFile;
        StandardErrorPath = logFile;
      };
    };

    launchd.agents.whisper-listener = lib.mkIf cfg.listener.enable (
      shortAgent "whisper-listener" cfg.listener.port listenerModel 4
    );

    launchd.agents.whisper-hints = lib.mkIf cfg.hints.enable (
      shortAgent "whisper-hints" cfg.hints.port hintsModel cfg.threads
    );

    xdg.configFile."voice/config.json".text = builtins.toJSON (
      {
        endpoint = "http://127.0.0.1:${toString cfg.port}/inference";
        inherit (cfg) languages model vocabulary;
      }
      // lib.optionalAttrs cfg.listener.enable {
        listener = "http://127.0.0.1:${toString cfg.listener.port}/inference";
      }
      // lib.optionalAttrs cfg.hints.enable {
        hints = "http://127.0.0.1:${toString cfg.hints.port}/inference";
      }
      // lib.optionalAttrs cfg.llm.enable {
        llm = {
          chat = "http://127.0.0.1:${toString cfg.llm.chatPort}/v1/chat/completions";
          embeddings = "http://127.0.0.1:${toString cfg.llm.embeddingsPort}/v1/embeddings";
        }
        // lib.optionalAttrs cfg.llm.repair.enable {
          repair = "http://127.0.0.1:${toString cfg.llm.repair.port}/v1/chat/completions";
        };
      }
    );
  };
}
