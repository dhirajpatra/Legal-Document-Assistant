#!/usr/bin/env bash
set -euo pipefail

# ==========================================
# Config (change if you like)
# ==========================================
APP_DIR="${HOME}/Legal-Document-Assistant"
REPO_URL="https://github.com/dhirajpatra/Legal-Document-Assistant.git"
BRANCH="main"
SLM_MODEL="${1:-}"

if [[ "${SLM_MODEL}" == "--model" ]]; then
  SLM_MODEL="${2:-}"
fi

: "${SLM_MODEL:=llama3.2:3b}"      # default small model (≈2GB)
STREAMLIT_PORT="${STREAMLIT_PORT:-8501}"

# ==========================================
# Helpers
# ==========================================
have_cmd() { command -v "$1" >/dev/null 2>&1; }

detect_pkg_manager() {
  if have_cmd apt-get; then echo "apt"; return; fi
  if have_cmd dnf; then echo "dnf"; return; fi
  echo "unknown"
}

install_linux_prereqs() {
  local pmgr
  pmgr="$(detect_pkg_manager)"
  if [[ "$pmgr" == "apt" ]]; then
    sudo apt-get update -y
    sudo apt-get install -y git python3 python3-venv python3-pip \
      tesseract-ocr tesseract-ocr-eng # OCR core + English lang
  elif [[ "$pmgr" == "dnf" ]]; then
    sudo dnf install -y git python3 python3-venv python3-pip \
      tesseract tesseract-langpack-eng
  else
    echo "Unsupported distro: please install git, python3-venv, pip, and tesseract manually."
    echo "See Tesseract docs for your distro." >&2
    # https://tesseract-ocr.github.io/tessdoc/Downloads.html
  fi
}

install_ollama() {
  if ! have_cmd ollama; then
    # Official install for Linux
    curl -fsSL https://ollama.com/install.sh | sh
    # installs service on most distros
    # Starts a systemd service `ollama` (localhost:11434)
  fi
  # Ensure service is up (won't fail if not systemd-managed)
  (sudo systemctl start ollama || true) 2>/dev/null || true
  # Pull chosen small model
  ollama pull "${SLM_MODEL}"
}

clone_or_update_repo() {
  if [[ -d "${APP_DIR}/.git" ]]; then
    echo "Repo exists; pulling latest..."
    git -C "${APP_DIR}" fetch --all
    git -C "${APP_DIR}" checkout "${BRANCH}"
    git -C "${APP_DIR}" pull --rebase
  else
    git clone --branch "${BRANCH}" "${REPO_URL}" "${APP_DIR}"
  fi
}

setup_python() {
  cd "${APP_DIR}"
  if [[ ! -d venv ]]; then
    python3 -m venv venv
  fi
  source venv/bin/activate
  python -m pip install --upgrade pip wheel
  if [[ -f requirements.txt ]]; then
    pip install -r requirements.txt
  else
    # Fallback to minimal deps if requirements.txt is missing
    pip install streamlit langchain pytesseract pypdf2
  fi
}

setup_envfile() {
  cd "${APP_DIR}"
  if [[ -f .env.example && ! -f .env ]]; then
    cp .env.example .env
  fi
  # Append/ensure local LLM config (safe to duplicate; last wins)
  {
    echo ""
    echo "# ----- Local LLM / Ollama -----"
    echo "LLM_PROVIDER=ollama"
    echo "OLLAMA_HOST=http://localhost:11434"
    echo "OLLAMA_BASE_URL=http://localhost:11434"
  }
}