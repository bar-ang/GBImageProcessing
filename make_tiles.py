from PIL import Image
import numpy as np
import pandas as pd
import sys
from sklearn.cluster import KMeans
import matplotlib.pyplot as plt

MAX_TILES = 256
VRAM_ONLY_MAX_TILES = 256

def calc_pic_size(orig_size, base_size):
    h_percent = (base_size / float(orig_size[1]))
    w_size = int((float(orig_size[0]) * float(h_percent)))
    base_size += (8 - base_size) % 8

    if w_size <= base_size:
        w_size += (8 - w_size) % 8
        return w_size, base_size

    w_percent = (base_size / float(orig_size[0]))
    h_size = int((float(orig_size[1]) * float(w_percent)))
    h_size += (8 - h_size) % 8

    return base_size, h_size

def reduce_num_blocks(blocks, num_blocks):
    values = blocks_sort(blocks)
        
    kmeans = KMeans(n_clusters=num_blocks, n_init="auto")
    labels = kmeans.fit_predict(values.reshape(-1, 1))
    centers = kmeans.cluster_centers_
    ranks = np.searchsorted(np.sort(np.unique(centers)), centers)

    flat = blocks.reshape(blocks.shape[0], -1)
    df = pd.DataFrame(flat)
    df['label'] = labels

    agg = df.groupby('label').mean()
    result = agg.to_numpy().reshape(-1, blocks.shape[1], blocks.shape[2]).astype(np.uint64)

    return result, labels

def reduce_color_pallette(pixels, num_colors=4):
    shape = pixels.shape

    h, w, _ = pixels.shape
    pixels_2d = pixels.reshape(-1, 3)

    # Run K-Means with k colors
    kmeans = KMeans(n_clusters=num_colors, n_init="auto")
    labels = kmeans.fit_predict(pixels_2d)


    # Rank colors by intensity (darkest color=0, brightest color=3)
    centers = np.linalg.norm(kmeans.cluster_centers_[labels], axis=1)
    ranks = np.searchsorted(np.sort(np.unique(centers)), centers)

    # Replace each pixel with its cluster's centroid rank
    # import pdb;pdb.set_trace()
    return ranks.reshape(h, w).astype(np.uint8)

def block_to_tile(block):
    lst = []
    for row in block:
        bbytes = [0, 0]
        for i, v in enumerate(row):
            bbytes[0] = (bbytes[0] << 1) | (int(v) & 1)
            bbytes[1] = (bbytes[1] << 1) | ((int(v) & 2) >> 1)            
        lst += bbytes

    return bytes(lst)

def make_binary_tilemap(tmap):
    b = []
    for row in tmap:
        for tile in row:
            b.append(tile)

    return bytes(b)

def concat_blocks(blocks, margin=1, fill_value=4):
    blocks = np.array(blocks)
    
    # Handle shape (N, h, w) by converting to a square grid
    if blocks.ndim == 3:
        N, h, w = blocks.shape
        cols = int(np.ceil(np.sqrt(N)))
        rows = int(np.ceil(N / cols))
        padded = np.zeros((rows * cols, h, w), dtype=blocks.dtype)
        padded[:N] = blocks
        blocks = padded.reshape(rows, cols, h, w)
    elif blocks.ndim == 4:
        rows, cols, h, w = blocks.shape
    else:
        raise ValueError("blocks must have shape (N, h, w) or (rows, cols, h, w)")
    
    # Compute output image size
    H = rows * h + (rows - 1) * margin
    W = cols * w + (cols - 1) * margin
    glued = np.full((H, W), fill_value, dtype=blocks.dtype)
    
    # Paste blocks with margins
    for r in range(rows):
        for c in range(cols):
            y = r * (h + margin)
            x = c * (w + margin)
            glued[y:y+h, x:x+w] = blocks[r, c]
    
    return glued

def remove_duplicate_blocks(blocks):
    blocks = np.asarray(blocks)
    
    # Flatten to a simple list of blocks
    if blocks.ndim == 4:
        rows, cols, h, w = blocks.shape
        flat_blocks = blocks.reshape(-1, h * w)
    elif blocks.ndim == 3:
        N, h, w = blocks.shape
        rows = cols = None
        flat_blocks = blocks.reshape(-1, h * w)
    else:
        raise ValueError("blocks must have shape (N, h, w) or (rows, cols, h, w)")
    
    # Use np.unique to find distinct blocks
    unique_blocks, inverse = np.unique(flat_blocks, axis=0, return_inverse=True)
    unique_blocks = unique_blocks.reshape(-1, h, w)
    
    # Build tilemap showing which unique tile corresponds to each original
    if rows is not None:
        tilemap = inverse.reshape(rows, cols)
    else:
        tilemap = inverse

    return unique_blocks, tilemap

def rebuild_from_blocks(blocks, tmap):
    blocks = np.asarray(blocks)
    tmap = np.asarray(tmap)

    N, h, w = blocks.shape
    rows, cols = tmap.shape

    # Create empty result
    image = np.zeros((rows * h, cols * w), dtype=blocks.dtype)

    for r in range(rows):
        for c in range(cols):
            block_index = tmap[r, c]
            image[r*h:(r+1)*h, c*w:(c+1)*w] = blocks[block_index]

    return image


def blocks_sort(blocks):
    diff = blocks - blocks[0]
    vmat = np.std(diff, axis=(1, 2))
    mmat = np.median(diff, axis=(1, 2))
    # import pdb; pdb.set_trace()
    return 20*vmat + ((vmat.max()-vmat))*mmat

def main(argv):
    if len(argv) < 2:
        print("must provide a picture")
        sys.exit(-1)
    
    img = Image.open(argv[1]).convert("RGB")
    img = img.resize((32*8, 32*8))
    
    # Convert to NumPy array
    pixels = np.array(img)
    new_pixels = reduce_color_pallette(pixels)

    # Chop the matrix into 8x8 blocks
    h, w = new_pixels.shape
    blocks = new_pixels.reshape(h//8, 8, w//8, 8)
    blocks = blocks.swapaxes(1, 2)


    blocks, tmap = remove_duplicate_blocks(blocks)
    print(f"image contains {len(blocks)} different blocks")

    if len(blocks) > MAX_TILES:
        print("reducing number of blocks")
        blocks, block_to_center = reduce_num_blocks(blocks, num_blocks=MAX_TILES)
        reduced_tmap = block_to_center[tmap]        
    else:
        reduced_tmap = tmap

    # glued = concat_blocks(blocks)
    # plt.imshow(glued)
    # plt.show()

    rebuilded = rebuild_from_blocks(blocks, reduced_tmap)
    reduced_tmap = (reduced_tmap - 128) % 256
    


    # Converting the blocks into binary tiles & tilemap
    all_tiles = [block_to_tile(block) for block in blocks]

    print(f"{len(all_tiles)} tiles generated.")
    assert len(all_tiles) <= MAX_TILES

    b = b''
    for tile in all_tiles:
        b += tile

    with open("tiles.2bpp", "wb") as f:
        f.write(b)


    if MAX_TILES <= VRAM_ONLY_MAX_TILES:
        tilemap = make_binary_tilemap(reduced_tmap)
        with open("tilemap.2bpp", "wb") as f:
            f.write(tilemap)

    plt.imshow(rebuilded)
    plt.show()

if __name__ == "__main__":
    main(sys.argv)
