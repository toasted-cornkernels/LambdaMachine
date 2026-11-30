# A local general-purpose assistant model, served OpenAI-style (with llama.cpp's
# web UI) on 127.0.0.1. Emacs's gptel talks to it as "Inkling".
#
# Inkling 2 Mini (Thinking Machines, US): the strongest US open-weight model
# that fits the iMac (Plotly's DataAnalyticsBench, November 2026: 36/43, behind
# only 500B+ models whose smallest quants exceed 128 GB). A 26B looped MoE,
# ~5.4B effective active parameters a token. ggml-org's NVFP4 keeps the
# checkpoint's own NVFP4 experts (KL 0.0029 vs BF16, same as Q8_0) at 17.6 GB.
# On the iMac's CPU: ~6.3 tokens/s writing, ~27 reading. Q8_0 was slower (4.7)
# and the Vulkan GPU no help, since the experts can't fit its 8 GB.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.assistant;
  llamaCpp = pkgs.callPackage ../packages/llama-cpp.nix { };
  logFile = "${config.home.homeDirectory}/Library/Logs/llama-assistant.log";

  model = pkgs.fetchurl {
    name = "Inkling-2-Mini-NVFP4.gguf";
    url = "https://huggingface.co/ggml-org/Inkling-2-Mini-GGUF/resolve/0bdc580634ceac4c4d921f452777bf44228de9af/Inkling-2-Mini-NVFP4.gguf";
    sha256 = "d4fcaf47c7f3efbbe057bcf2e516076b7a517017308284b2032c92851edfbd37";
  };
in
{
  options.assistant = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 8184;
    };
    threads = lib.mkOption {
      type = lib.types.int;
      # The iMac's 10 cores; more threads only slow writing down.
      default = 10;
    };
  };

  config = lib.mkIf cfg.enable {
    launchd.agents.llama-assistant = {
      enable = true;
      config = {
        ProgramArguments = [
          "${llamaCpp}/bin/llama-server"
          "--host"
          "127.0.0.1"
          "--port"
          (toString cfg.port)
          "--model"
          "${model}"
          "--alias"
          "inkling-2-mini"
          "--threads"
          (toString cfg.threads)
          "--parallel"
          "1"
          "--n-gpu-layers"
          "0"
          # 4 GB of KV cache; only 8 of its 48 layer passes keep full attention.
          "--ctx-size"
          "131072"
          # Thinking Machines' generation config.
          "--temp"
          "1.0"
        ];
        RunAtLoad = true;
        KeepAlive = true;
        # Yield to the voice servers, which someone is waiting on.
        ProcessType = "Standard";
        StandardOutPath = logFile;
        StandardErrorPath = logFile;
      };
    };
  };
}
