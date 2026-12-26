#include "DGGameMode.h"
#include "DGGameInstance.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"

ADGGameMode::ADGGameMode()
{
	PrimaryActorTick.bCanEverTick = false;
	DefaultPawnClass = nullptr;
	HUDClass = nullptr;
	PlayerControllerClass = APlayerController::StaticClass();
}

void ADGGameMode::StartPlay()
{
	Super::StartPlay();

	if (UDGGameInstance* GI = Cast<UDGGameInstance>(GetGameInstance()))
	{
		GI->StartGame();
	}
}
