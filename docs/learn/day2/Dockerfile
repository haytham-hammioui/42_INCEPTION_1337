FROM debian:13

RUN apt-get update &&\
    apt-get install -y nginx procps&&\
    rm -rf /var/lib/apt/lists/*

RUN echo "HYYYYYYYYYYY"

WORKDIR /var/www/html

COPY test.txt ./

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]

#to build the docker file use the following command: "sudo docker build -t test"
#then "sudo docker images" to check if the image is created or not
#to run the image use the following command: "sudo docker run --name day2-nginx -p 8080:80 test"
#then "docker ps" to check if the container is running or not or visit "http://localhost:8080/test.txt" to check if the file is copied or not
# to stop the container use the following command: "sudo docker stop day2-nginx"