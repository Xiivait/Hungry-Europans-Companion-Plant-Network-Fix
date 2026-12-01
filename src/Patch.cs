using System;
using System.Collections.Generic;
using System.Linq;
using System.Numerics;
using System.Reflection;
using System.Reflection.Emit;
using Barotrauma.Items.Components;
using Barotrauma.Plugins;
using HarmonyLib;

[assembly: AssemblyMetadata("GameVersion", "1.15.33.2")]

namespace HECompanionPlantNetworkFix;

public sealed class PlantNetworkPlugin : IBarotraumaPlugin
{
    private const string PatchId = "community.hungryeuropans.companion.plantnetwork";
    private static readonly Version SupportedGame = new(1, 15, 33, 2);
    private const string HungryEuropansId = "2954998725";
    private const string HungryEuropansVersion = "2.0.50";
#if SERVER
    private const string TargetName = "ServerEventWrite";
    private const int ExpectedCalls = 2;
#else
    private const string TargetName = "ClientEventRead";
    private const int ExpectedCalls = 1;
#endif
    private static readonly HashSet<string> PlantIds = new(StringComparer.OrdinalIgnoreCase)
    {
        "creepingorangevineseed", "tobaccovineseed", "saltvineseed", "raptorbaneseed",
        "bubbleberryvineseed", "popnutvineseed", "bananaseed", "pomaccoseed",
        "saltgrenadeseed", "raptorpomseed", "raptorbaccoseed", "bananacigarseed",
        "bananagunseed", "nutberrybrushseed", "he-seaweed"
    };

    private static readonly MethodInfo Getter = AccessTools.PropertyGetter(typeof(Growable), nameof(Growable.MaximumVines));
    private Harmony? harmony;
    private MethodInfo? target;

    public void Init()
    {
        if (harmony != null) { return; }
        if (typeof(Growable).Assembly.GetName().Version != SupportedGame)
        {
            throw new NotSupportedException($"Hungry Europans Plant Network Fix requires Barotrauma {SupportedGame}.");
        }

        target = AccessTools.DeclaredMethod(typeof(Growable), TargetName)
            ?? throw new MissingMethodException(typeof(Growable).FullName, TargetName);
        harmony = new Harmony(PatchId);
        try
        {
            harmony.Patch(target, transpiler: new HarmonyMethod(typeof(PlantNetworkPlugin), nameof(Transpile)));
            Console.WriteLine($"[HE Plant Network Fix 0.1.1] {TargetName} uses the native prefab offset width for Hungry Europans {HungryEuropansVersion}.");
        }
        catch
        {
            Dispose();
            throw;
        }
    }

    public void OnContentLoaded() { }

    public void Dispose()
    {
        if (target != null) { harmony?.Unpatch(target, HarmonyPatchType.All, PatchId); }
        harmony = null;
        target = null;
    }

    private static IEnumerable<CodeInstruction> Transpile(IEnumerable<CodeInstruction> instructions)
    {
        var code = instructions.ToList();
        var calls = code.Where(i => (i.opcode == OpCodes.Call || i.opcode == OpCodes.Callvirt) && Equals(i.operand, Getter)).ToArray();
        if (calls.Length != ExpectedCalls)
        {
            throw new InvalidOperationException($"{TargetName}: expected {ExpectedCalls} MaximumVines calls, found {calls.Length}.");
        }

        var replacement = AccessTools.Method(typeof(PlantNetworkPlugin), nameof(WireMaximum));
        foreach (var instruction in calls)
        {
            instruction.opcode = OpCodes.Call;
            instruction.operand = replacement;
        }
#if SERVER
        // The first getter writes a growth event. The second writes the health-only sentinel.
        calls[0].operand = AccessTools.Method(typeof(PlantNetworkPlugin), nameof(WireMaximumForGrowth));
#endif
        return code;
    }

    private static int WireMaximum(Growable growable)
    {
        var prefab = growable.Item.Prefab;
        var package = growable.Item.ContentPackage;
        if (package == null || package.ModVersion != HungryEuropansVersion
            || !package.UgcId.TryUnwrap(out var workshopId) || workshopId.StringRepresentation != HungryEuropansId
            || !PlantIds.Contains(prefab.Identifier.ToString()))
        {
            return growable.MaximumVines;
        }

        var element = prefab.ConfigElement.GetChildElement(nameof(Growable));
        return element?.GetAttributeInt(nameof(Growable.MaximumVines), 32) ?? growable.MaximumVines;
    }

#if SERVER
    private static int WireMaximumForGrowth(Growable growable)
    {
        int wireMaximum = WireMaximum(growable);
        if (wireMaximum == growable.MaximumVines || growable.Vines.Count <= 32) { return wireMaximum; }

        // Native growth batches begin at offsets 0, 32, 64, ...; code 0 is the health sentinel.
        int width = BitOperations.Log2((uint)(wireMaximum + 1)) + 1;
        long highestEncodableOffset = (1L << width) - 2;
        int lastBatchOffset = ((growable.Vines.Count - 1) / 32) * 32;
        if (lastBatchOffset > highestEncodableOffset)
        {
            throw new InvalidOperationException($"[HE Plant Network Fix] {growable.Item.Prefab.Identifier} has {growable.Vines.Count} saved vines, beyond the native offset capacity for this prefab.");
        }
        return wireMaximum;
    }
#endif
}
