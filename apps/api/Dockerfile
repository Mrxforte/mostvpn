FROM python:3.12-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
WORKDIR /app
COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt
COPY mostvpn_api ./mostvpn_api
RUN useradd --uid 10001 --create-home appuser
USER appuser
EXPOSE 8000
CMD ["uvicorn", "mostvpn_api.server:app", "--host", "0.0.0.0", "--port", "8000", "--no-access-log", "--proxy-headers"]
