FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src
COPY Directory.Build.props Directory.Packages.props global.json ./
COPY src/ src/
RUN dotnet publish src/Messenger.Api/Messenger.Api.csproj -c Release -o /publish
RUN dotnet tool install --tool-path /tools dotnet-ef --version 10.0.12 \
    && /tools/dotnet-ef migrations bundle \
        --project src/Messenger.Infrastructure \
        --startup-project src/Messenger.Infrastructure \
        --configuration Release \
        --output /publish/efbundle

FROM mcr.microsoft.com/dotnet/aspnet:10.0
WORKDIR /app
COPY --from=build /publish/ .
ENV ASPNETCORE_HTTP_PORTS=8080
USER $APP_UID
ENTRYPOINT ["dotnet", "Messenger.Api.dll"]
