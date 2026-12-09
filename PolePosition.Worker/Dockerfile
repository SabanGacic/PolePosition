FROM mcr.microsoft.com/dotnet/sdk:9.0 AS build
WORKDIR /src

COPY PolePosition.Contracts/PolePosition.Contracts.csproj PolePosition.Contracts/
COPY PolePosition.Worker/PolePosition.Worker.csproj PolePosition.Worker/
RUN dotnet restore PolePosition.Worker/PolePosition.Worker.csproj

COPY PolePosition.Contracts/ PolePosition.Contracts/
COPY PolePosition.Worker/ PolePosition.Worker/
RUN dotnet publish PolePosition.Worker/PolePosition.Worker.csproj -c Release -o /app/publish --no-restore

FROM mcr.microsoft.com/dotnet/runtime:9.0 AS final
WORKDIR /app
COPY --from=build /app/publish .
ENTRYPOINT ["dotnet", "PolePosition.Worker.dll"]