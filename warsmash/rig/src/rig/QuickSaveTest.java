package rig;
import com.etheller.warsmash.viewer5.handlers.w3x.War3MapViewer;
import com.etheller.warsmash.viewer5.handlers.w3x.save.QuickSave;
import com.etheller.warsmash.viewer5.handlers.w3x.simulation.CSimulation;
import com.etheller.warsmash.viewer5.handlers.w3x.simulation.CUnit;
import com.etheller.warsmash.viewer5.handlers.w3x.simulation.abilities.targeting.AbilityPointTarget;
import com.etheller.warsmash.viewer5.handlers.w3x.simulation.orders.OrderIds;
import java.util.*;
/** Quicksave: save at one tick, run on to a later tick, load the save, run to the same later tick again: the two states must match. */
public class QuickSaveTest extends Scenario {
  static final int ORDER_AT = 40, SAVE_AT = Integer.parseInt(System.getenv().getOrDefault("SAVEAT", "120")), RUN = Integer.parseInt(System.getenv().getOrDefault("RUN", "200"));
  byte[] saved; int saveTick, endTick; String before; boolean loaded; int loadFrame;
  static String digest(CSimulation s) {
    long h = 1125899906842597L; int units = 0, abil = 0; for (CUnit u : s.getUnits()) { units++; h = 31 * h + u.getHandleId(); h = 31 * h + u.getTypeId().getValue(); h = 31 * h + Float.floatToIntBits(u.getX()); h = 31 * h + Float.floatToIntBits(u.getY()); h = 31 * h + Float.floatToIntBits(u.getLife()); h = 31 * h + Float.floatToIntBits(u.getMana()); h = 31 * h + u.getPlayerIndex(); h = 31 * h + Float.floatToIntBits(u.getFacing()); abil += u.getAbilities().size(); h = 31 * h + (u.isDead() ? 1 : 0); h = 31 * h + (u.getCurrentBehavior() == null ? 0 : u.getCurrentBehavior().getClass().getName().hashCode()); }
    return "tick " + s.getGameTurnTick() + " units " + units + " abilities " + abil + " hash " + h;
  }
  public boolean frame(War3MapViewer v, int n) {
    CSimulation s = v.simulation;
    try {
      if (n == ORDER_AT) {
        CUnit target = null; for (CUnit u : s.getUnits()) if (u.getPlayerIndex() == 1 && !u.isBuilding()) { target = u; break; }
        int k = 0; for (CUnit u : new ArrayList<>(s.getUnits())) if (u.getPlayerIndex() == 0 && !u.isBuilding() && target != null) { if (System.getenv("FIGHT") != null) u.setPointAndCheckUnstuck(target.getX() - 300 + 40 * (k % 5), target.getY() - 200 + 40 * (k / 5), s, true); k++; u.order(s, OrderIds.attack, new AbilityPointTarget(target.getX(), target.getY())); }
        System.err.println("RIG: ordered, target " + (target == null ? "none" : target.getX() + "," + target.getY()));
      }
      if (n == SAVE_AT) { long t0 = System.nanoTime(); saved = QuickSave.snapshot(v); saveTick = s.getGameTurnTick(); QuickSave.lastDropped.entrySet().stream().sorted((a, b) -> b.getValue() - a.getValue()).forEach(e -> System.err.println("RIG: QUICKSAVE dropped " + e.getValue() + " x " + e.getKey())); System.err.println("RIG: QUICKSAVE saved at tick " + saveTick + ": " + saved.length + " bytes in " + (System.nanoTime() - t0) / 1000000 + " ms; " + digest(s)); }
      if (n == SAVE_AT + RUN && !loaded) { endTick = s.getGameTurnTick(); before = digest(s); System.err.println("RIG: QUICKSAVE uninterrupted at end: " + before);
        long t0 = System.nanoTime(); QuickSave.restore(v, saved); loaded = true; loadFrame = n; System.err.println("RIG: QUICKSAVE loaded in " + (System.nanoTime() - t0) / 1000000 + " ms: " + digest(v.simulation)); }
      if (loaded && v.simulation.getGameTurnTick() >= endTick) { String after = digest(v.simulation); System.err.println("RIG: QUICKSAVE reloaded run at the same tick: " + after); check(after.equals(before), "state after load and the same ticks equals the uninterrupted run"); return true; }
      if (loaded && n > loadFrame + RUN * 3) { check(false, "did not reach the end tick"); return true; }
    } catch (Throwable t) { t.printStackTrace(); failed = true; return true; }
    return false;
  }
}
