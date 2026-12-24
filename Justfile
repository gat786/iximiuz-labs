buildpacks:
	labctl content push -fw tutorial creating-docker-images-without-writing-dockerfiles-using-buildpacks-4c989678

buildpacks-01:
  labctl content push -fw tutorial what-are-buildpacks-0a47f9e0

nginx-as-a-webserver:
  labctl content push -fw tutorial nginx-as-a-webserver-f0115e90

http-requests-using-socat:
  labctl content push -fw tutorial http-requests-using-socat-37621c40 \
    --dir http-requests-using-socat
