FROM node:20-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
      python3 python3-pip python3-venv git openssh-client ca-certificates \
    && rm -rf /var/lib/apt/lists/*

RUN npm install -g @anthropic-ai/claude-code

WORKDIR /app

COPY requirements.txt .
RUN python3 -m venv /opt/venv \
    && /opt/venv/bin/pip install --no-cache-dir -r requirements.txt
ENV PATH="/opt/venv/bin:$PATH"

COPY app.py entrypoint.sh ./
RUN chmod +x entrypoint.sh

ENV WORKSPACE=/workspace
RUN mkdir -p /workspace

EXPOSE 8080

CMD ["./entrypoint.sh"]
