using System.Collections.Generic;
using Godot;

[GlobalClass]
[Icon("uid://b2ino33kcma0")]
public partial class SimInteractionComponent : Node2D
{
    
    /// <summary>
    /// The CollisionShape2D used to detect the cells that are touching the object. If the CollisionShape2D is created without a CollisionObject2D parent, the warning displayed in the editor can be ignored.
    /// </summary>
    [Export] public CollisionShape2D Shape;
    /// <summary>
    /// The PowderSimulation node used to get the cells for interaction.
    /// </summary>
    [Export] public PowderSimulation Simulation;

    /// <summary>
    /// Searches every Cell in the chunks that overlap the given <c>Shape</c> and returns those that overlap the <c>Shape</c>.
    /// </summary>
    /// <returns>A Dictionary that contains the Elements that overlap the given <c>Shape</c> and how many times they appear.</returns>
    public Dictionary<Elements.AllElements, int> GetElementOverlaps()
    {
        // create the cell shape and transform to be used in the loop
        CircleShape2D cellShape = new CircleShape2D();
        cellShape.Radius = 0.01f;
        Transform2D cellTransform = new Transform2D();

        // initialize the return dict and list
        Dictionary<Elements.AllElements, int> elementOverlaps = new Dictionary<Elements.AllElements, int>{};

        List<SandInfo.Chunk> overlappingChunks = GetOverlappingChunks();

        foreach(SandInfo.Chunk chunk in overlappingChunks)
        {
            foreach(SandInfo.Cell cell in chunk.Cells)
            {
                cellTransform.Origin = Simulation.LocalToWorld(cell.Position);
                
                if(Shape.Shape.Collide(Shape.GlobalTransform, cellShape, cellTransform))
                {
                    if(cell.Element == Elements.AllElements.AIR)
                    {
                        continue;
                    }

                    if(elementOverlaps.TryGetValue(cell.Element, out int num) == false)
                    {
                        elementOverlaps.Add(cell.Element, 1);
                    }
                    else
                    {
                        elementOverlaps[cell.Element] = num + 1;
                    }
                }
            }
        }

        return elementOverlaps;
    }


    /// <summary>
    /// Searches every Cell in the chunks that overlap the given <c>Shape</c> and returns those that overlap the <c>Shape</c>. Returns a Godot dictionary,
    /// making this function usable for GDScript scripts.
    /// </summary>
    /// <returns>A Dictionary that contains the Elements (StringName instead of C# enum) that overlap the given <c>Shape</c> and how many times they appear.</returns>
    public Godot.Collections.Dictionary<StringName, int> GetElementOverlapsGD()
    {
        Dictionary<Elements.AllElements, int> overlaps = GetElementOverlaps();

        Godot.Collections.Dictionary<StringName, int> returnDict = new Godot.Collections.Dictionary<StringName, int>{}; 

        foreach(Elements.AllElements key in overlaps.Keys)
        {
            returnDict.Add(key.ToString(), overlaps[key]);
        }

        return returnDict;
    }

    /// <summary>
    /// Searches all active chunks in <c>Simulation</c> and returns a list of chunks that overlap the given <c>Shape</c>.
    /// </summary>
    /// <returns>The chunks that overlap <c>Shape</c>.</returns>
    public List<SandInfo.Chunk> GetOverlappingChunks()
    {
        List<SandInfo.Chunk> overlappingChunks = new List<SandInfo.Chunk>{};

        // initialize the shape and transform outside of the loop for performance
        RectangleShape2D chunkShape = new RectangleShape2D();
        float sideLength = Simulation.IndividualChunkSize * Simulation.PixelScale;
        chunkShape.Size = new Vector2(sideLength, sideLength);

        Transform2D globalChunkTransform = Transform2D.Identity;

        foreach(SandInfo.Chunk chunk in Simulation.Chunks.Values)
        {
            // generate a world-space transform for the chunk
            globalChunkTransform.Origin = Simulation.ChunkLocalToWorld(chunk.ChunkPosition);

            if(Shape.Shape.Collide(Shape.GlobalTransform, chunkShape, globalChunkTransform))
            {
                overlappingChunks.Add(chunk);
            }
        }

        return overlappingChunks;
    }

}
