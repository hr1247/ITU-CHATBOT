# ITU Assistant

A RAG-based campus chatbot for Information Technology University (ITU) Lahore.
It answers questions about admissions, fees, programs and policies, with source citations.

This is an independent project, not an official ITU service.

## Features
- Local models through Ollama, with no cloud LLM APIs
- Hybrid search (keyword and semantic)
- Answers grounded in ITU web pages and curated documents
- Sync job that uploads only new or changed documents

## Tech stack
Open WebUI, Docker, Ollama (qwen2.5:1.5b, nomic-embed-text), Python

## How to run
1. Install Docker and Ollama.
2. Run `ollama pull qwen2.5:1.5b` and `ollama pull nomic-embed-text`
3. Run `.\start_ollama.ps1`
4. Run `cd itu-chatbot-v2` and then `docker compose up -d`
5. Open http://localhost:3000
