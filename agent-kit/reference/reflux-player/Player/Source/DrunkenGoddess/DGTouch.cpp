#include "DGTouch.h"
#include "DGUI.h"
#include "DGMod.h"
#include "DGDirector.h"
#include "DGSearch.h"
#include "Brushes/SlateRoundedBoxBrush.h"
#include "Components/Widget.h"
#include "Engine/GameInstance.h"
#include "Engine/GameViewportClient.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"
#include "Styling/CoreStyle.h"
#include "Widgets/Images/SImage.h"
#include "Widgets/Layout/SBox.h"
#include "Widgets/Layout/SConstraintCanvas.h"
#include "Widgets/SOverlay.h"
#include "Widgets/SBoxPanel.h"
#include "Widgets/SViewport.h"
#include "Widgets/Text/STextBlock.h"

static const float Reach = 130, Dead = 14; // points of a 1080 line picture: full speed at Reach, a tap may wander by Dead
static const FVector2D MenuAt(90, 80); static const float MenuR = 46; // from the top right corner

FDGTouch& FDGTouch::Get() { static FDGTouch T; return T; }
bool FDGTouch::On()
{
#if PLATFORM_ANDROID || PLATFORM_IOS
	return !UDGUI::bPad;
#else
	static const bool b = FParse::Param(FCommandLine::Get(), TEXT("DGTouch")); return b && !UDGUI::bPad;
#endif
}
bool FDGTouch::Area(UDGUI* U, FVector2D& TL, FVector2D& Size, float& Scale)
{
	UGameViewportClient* V = U && U->GetGameInstance() ? U->GetGameInstance()->GetGameViewportClient() : nullptr; TSharedPtr<SViewport> W = V ? V->GetGameViewportWidget() : nullptr; if (!W) return false;
	const FGeometry& G = W->GetTickSpaceGeometry(); TL = FVector2D(G.LocalToAbsolute(FVector2f::ZeroVector)); Size = FVector2D(G.LocalToAbsolute(FVector2f(G.GetLocalSize()))) - TL;
	Scale = FMath::Min(Size.X / 1920, Size.Y / 1080); return Scale > 0;
}
bool FDGTouch::Down(UDGUI* U, const FPointerEvent& E)
{
	UDGDirector* D = U->Director(); FVector2D TL, Sz; float S; if (!D || !D->Walking() || U->InputLocked() || !Area(U, TL, Sz, S)) return false;
	FFinger F; F.From = F.At = FVector2D(E.GetScreenSpacePosition()); F.T = FPlatformTime::Seconds(); const FVector2D P = F.From - TL;
	auto Has = [this](int32 J) { for (auto& X : Fingers) if (X.Value.Job == J) return true; return false; };
	if (FVector2D::Distance(P, FVector2D(Sz.X - MenuAt.X * S, MenuAt.Y * S)) < MenuR * 1.4f * S) F.Job = Menu;
	else if (P.X < Sz.X * .42f && !Has(Walk)) F.Job = Walk;
	else if (!Has(Look)) F.Job = Look;
	Fingers.Add(E.GetPointerIndex(), F); return true;
}
bool FDGTouch::Move(UDGUI* U, const FPointerEvent& E)
{
	FFinger* F = Fingers.Find(E.GetPointerIndex()); if (!F) return false;
	FVector2D TL, Sz; float S; if (!Area(U, TL, Sz, S)) return true;
	const FVector2D Now(E.GetScreenSpacePosition()), By = Now - F->At; F->At = Now; const FVector2D Off = (Now - F->From) / S; if (Off.Size() > Dead) F->bMoved = true;
	if (F->Job == Walk) { const FVector2D V = (Off / Reach).GetClampedToMaxSize(1); Stick = V.Size() < .15 ? FVector2D::ZeroVector : FVector2D(-V.Y, V.X); }
	// a swipe across half the screen turns by about a quarter at the default sensitivity (mouse counts x .07 x 2.25)
	if (F->Job == Look && F->bMoved) U->Moved += By / S * .6;
	return true;
}
bool FDGTouch::Up(UDGUI* U, const FPointerEvent& E)
{
	FFinger F; if (!Fingers.RemoveAndCopyValue(E.GetPointerIndex(), F)) return false;
	if (F.Job == Walk) Stick = FVector2D::ZeroVector;
	if (!F.bMoved && FPlatformTime::Seconds() - F.T < .4 && U->Director() && U->Director()->Walking()) { if (F.Job == Menu) U->HandleKey(EKeys::Tab, false); else U->Director()->Key(EKeys::LeftMouseButton); }
	return true;
}
/** Fingers still down when a dialogue or menu comes up belong to nothing any more, but must not press anything in it either. */
void FDGTouch::Reset(UDGUI*) { for (auto& F : Fingers) F.Value.Job = Nothing; Stick = FVector2D::ZeroVector; }

bool FDGTouch::Over(const UWidget* W) { return W && (W->IsHovered() || (On() && W->GetCachedGeometry().IsUnderLocation(Get().Last))); }
bool FDGTouch::Pointer(UDGUI* U, FVector2D& P) const { FVector2D TL, Sz; float S; if (!Area(U, TL, Sz, S) || Last.X < -1e5) return false; P = (Last - TL) / S; return true; }

void FDGTouch::Draw(UDGUI* U)
{
	UGameViewportClient* V = U && U->GetGameInstance() ? U->GetGameInstance()->GetGameViewportClient() : nullptr; TSharedPtr<SViewport> Vp = V ? V->GetGameViewportWidget() : nullptr; if (!Vp) return;
	const bool b = On() && U->Director() && U->Director()->Walking();
	if (!b) { if (View) View->SetVisibility(EVisibility::Collapsed); if (!Stick.IsZero() || Fingers.Num()) Reset(U); return; }
	if (!View || Host.Pin() != Vp)
	{
		Host = Vp; const FLinearColor Line(.95f, .8f, .62f, .55f);
		static const FSlateRoundedBoxBrush Outer(FLinearColor(0, 0, 0, .25f), Reach, Line, 3), Inner(FLinearColor(.95f, .8f, .62f, .45f), 48.f), Round(FLinearColor(0, 0, 0, .4f), MenuR, Line, 3), Bar(FLinearColor(.95f, .8f, .62f, .8f), 2.f);
		TSharedRef<SVerticalBox> Bars = SNew(SVerticalBox); for (int32 I = 0; I < 3; ++I) Bars->AddSlot().AutoHeight().Padding(0, 4)[SNew(SBox).WidthOverride(38).HeightOverride(5)[SNew(SImage).Image(&Bar)]];
		SAssignNew(View, SOverlay).Visibility(EVisibility::HitTestInvisible)
		+ SOverlay::Slot()[SNew(SConstraintCanvas)
			+ SConstraintCanvas::Slot().Anchors(FAnchors(0, 0)).Alignment(FVector2D(.5, .5)).AutoSize(true).Offset(TAttribute<FMargin>::CreateLambda([this, U] { return Place(U, false); }))[SNew(SBox).WidthOverride(Reach * 2).HeightOverride(Reach * 2)[SNew(SImage).Image(&Outer)]]
			+ SConstraintCanvas::Slot().Anchors(FAnchors(0, 0)).Alignment(FVector2D(.5, .5)).AutoSize(true).Offset(TAttribute<FMargin>::CreateLambda([this, U] { return Place(U, true); }))[SNew(SBox).WidthOverride(96).HeightOverride(96)[SNew(SImage).Image(&Inner)]]
			+ SConstraintCanvas::Slot().Anchors(FAnchors(1, 0)).Alignment(FVector2D(.5, .5)).AutoSize(true).Offset(FMargin(-MenuAt.X, MenuAt.Y))[SNew(SBox).WidthOverride(MenuR * 2).HeightOverride(MenuR * 2)[SNew(SOverlay) + SOverlay::Slot()[SNew(SImage).Image(&Round)] + SOverlay::Slot().HAlign(HAlign_Center).VAlign(VAlign_Center)[Bars]]]];
		V->AddViewportWidgetContent(View.ToSharedRef(), 45);
	}
	View->SetVisibility(EVisibility::HitTestInvisible);
}
/** Where ring and knob are drawn: under the thumb, or waiting at the lower left. */
FMargin FDGTouch::Place(UDGUI* U, bool bKnob) const
{
	FVector2D TL, Sz; float S; if (!Area(U, TL, Sz, S)) return FMargin(0); FVector2D P(300, Sz.Y / S - 290), K = FVector2D::ZeroVector;
	for (auto& F : Fingers) if (F.Value.Job == Walk) { P = (F.Value.From - TL) / S; K = ((F.Value.At - F.Value.From) / S).GetClampedToMaxSize(Reach); }
	if (bKnob) P += K; return FMargin(P.X, P.Y, 0, 0);
}
