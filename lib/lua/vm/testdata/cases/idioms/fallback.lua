local tags={surface='gravel'}; local speeds={gravel=20}; print(speeds[tags.surface] or 5,speeds[tags.other] or 5)
