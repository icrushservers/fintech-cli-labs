# T2: package rates-api as an image.   Build:  docker build -t fintech/rates-api:1.0 lab11/rates-api
# Each TODO is one line. Check:  ./lab11/check.sh t2

# TODO 1: start FROM the official Python 3.12 slim image

# TODO 2: create a system user with UID 10001 and no home directory (useradd ...)

WORKDIR /app
# TODO 3: COPY app.py and rates.json into /app/

ENV PORT=8080 PYTHONUNBUFFERED=1
EXPOSE 8080
# TODO 4: switch to the non-root user (by UID)

HEALTHCHECK --interval=5s --timeout=3s --retries=5 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8080/health')" || exit 1
# TODO 5: the default command runs python /app/app.py (exec form: a JSON list)
