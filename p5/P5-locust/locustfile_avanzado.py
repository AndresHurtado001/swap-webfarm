from locust import HttpUser, TaskSet, task, between
import random


class ComportamientoCMS(TaskSet):
    def on_start(self):
        with self.client.get("/", verify=False, catch_response=True) as resp:
            if resp.status_code in (200, 301, 302):
                resp.success()

    @task(3)
    def ver_portada(self):
        with self.client.get("/index.php", verify=False, catch_response=True) as resp:
            if resp.status_code == 200:
                resp.success()

    @task(2)
    def ver_info(self):
        with self.client.get("/info.php", verify=False, catch_response=True) as resp:
            if resp.status_code == 200:
                resp.success()

    @task(2)
    def busqueda(self):
        terminos = ["swap", "docker", "nginx", "apache", "benchmark",
                     "load", "ssl", "locust", "iptables", "cms"]
        q = random.choice(terminos)
        with self.client.get("/index.php?s=" + q,
                             verify=False, catch_response=True) as resp:
            if resp.status_code == 200:
                resp.success()

    @task(1)
    def crear_comentario(self):
        with self.client.post("/index.php", data={
            "action": "comment",
            "post_id": random.randint(1, 10),
            "text": random.choice([
                "Gran articulo", "Excelente recurso",
                "Muy util para la practica", "Buen contenido"]),
        }, verify=False, catch_response=True) as resp:
            if resp.status_code in (200, 301, 302, 405):
                resp.success()

    @task(1)
    def navegar_pagina(self):
        with self.client.get("/index.php?page=" + str(random.randint(1, 5)),
                             verify=False, catch_response=True) as resp:
            if resp.status_code == 200:
                resp.success()

    @task(1)
    def carga_estatica(self):
        with self.client.get("/", verify=False, catch_response=True) as resp:
            if resp.status_code in (200, 301, 302):
                resp.success()


class UsuarioCMS(HttpUser):
    tasks = [ComportamientoCMS]
    wait_time = between(0.5, 3)
