from locust import HttpUser, TaskSet, task, between


class P5_andreshurtado(TaskSet):
    @task
    def load_index(self):
        self.client.get("/index.php", verify=False)


class P5_usuarios(HttpUser):
    tasks = [P5_andreshurtado]
    wait_time = between(1, 5)
