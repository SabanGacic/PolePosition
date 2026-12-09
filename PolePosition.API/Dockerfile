FROM mcr.microsoft.com/dotnet/sdk:9.0 AS build
WORKDIR /src

COPY PolePosition.Contracts/PolePosition.Contracts.csproj PolePosition.Contracts/
COPY PolePosition.API/PolePosition.API.csproj PolePosition.API/
RUN dotnet restore PolePosition.API/PolePosition.API.csproj

COPY PolePosition.Contracts/ PolePosition.Contracts/
COPY PolePosition.API/ PolePosition.API/
RUN dotnet publish PolePosition.API/PolePosition.API.csproj -c Release -o /app/publish --no-restore

FROM mcr.microsoft.com/dotnet/aspnet:9.0 AS final
RUN apt-get update \
    && apt-get install -y --no-install-recommends libfontconfig1 fonts-dejavu-core \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY --from=build /app/publish .
EXPOSE 8080
ENTRYPOINT ["dotnet", "PolePosition.API.dll"]
