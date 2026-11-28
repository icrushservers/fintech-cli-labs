# rates-api: small Python service. Build: docker build -t fintech/rates-api:1.0 lab11/rates-api
FROM python:3.12-slim

RUN useradd --system --uid 10001 --no-create-home api
WORKDIR /app
COPY app.py rates.json /app/

ENV PORT=8080 PYTHONUNBUFFERED=1
EXPOSE 8080
USER 10001
HEALTHCHECK --interval=5s --timeout=3s --retries=5 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8080/health')" || exit 1
CMD ["python", "/app/app.py"]
