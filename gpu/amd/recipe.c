/* gpu/amd/recipe.c: has Mesa's driver for AMD chips (RADV, MIT licensed) compile the desktop's shaders and write down the commands for one
 * draw with each, on this computer and without an AMD chip: RADV can pretend to have one. Built and run by gpu/amd/build.sh; gpu/amd/pick.py
 * picks the state out of what is written. No part of Mesa or of this file is in NeOS: only the numbers are.
 * Use: recipe LIBVULKAN_RADEON FOLDER_OF_SPV WIDTH HEIGHT NAME:CONSTS:SAMPLERS ...      (the first name is the vertex shader)
 * NEOS_DUMP names the file written to: bo ADDRESS SIZE, cs WORDS, pipe NAME FORMAT BLEND, mem ADDRESS WORDS */
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <vulkan/vulkan.h>

#define must(c) do { if (!(c)) { fprintf(stderr, "recipe.c:%d: not so: %s\n", __LINE__, #c); exit(1); } } while (0)
#define ok(c) do { VkResult _r = (c); if (_r) { fprintf(stderr, "recipe.c:%d: %d from %s\n", __LINE__, _r, #c); exit(1); } } while (0)
static PFN_vkGetInstanceProcAddr gipa; static VkInstance inst; static VkDevice dev;
#define I(f) ((PFN_##f)gipa(inst, #f))
#define D(f) ((PFN_##f)I(vkGetDeviceProcAddr)(dev, #f))

static VkShaderModule module(const char *dir, const char *name) {
   char p[512]; snprintf(p, sizeof p, "%s/%s.spv", dir, name); FILE *f = fopen(p, "rb"); must(f);
   static uint32_t w[1 << 18]; size_t n = fread(w, 4, 1 << 18, f); fclose(f);
   VkShaderModuleCreateInfo ci = { VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO, .codeSize = n * 4, .pCode = w }; VkShaderModule m;
   ok(D(vkCreateShaderModule)(dev, &ci, NULL, &m)); return m;
}
static VkDeviceMemory mem(VkMemoryRequirements r) {
   VkMemoryAllocateInfo ai = { VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO, .allocationSize = r.size }; must(r.memoryTypeBits); while (!(r.memoryTypeBits >> ai.memoryTypeIndex & 1)) ai.memoryTypeIndex++;
   VkDeviceMemory m; ok(D(vkAllocateMemory)(dev, &ai, NULL, &m)); return m;
}
static VkBuffer buffer(VkDeviceSize n, VkBufferUsageFlags u) {
   VkBufferCreateInfo ci = { VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO, .size = n, .usage = u }; VkBuffer b; VkMemoryRequirements r;
   ok(D(vkCreateBuffer)(dev, &ci, NULL, &b)); D(vkGetBufferMemoryRequirements)(dev, b, &r); ok(D(vkBindBufferMemory)(dev, b, mem(r), 0)); return b;
}
static VkImageView image(VkFormat f, unsigned w, unsigned h, VkImageUsageFlags u) {
   VkImageCreateInfo ci = { VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO, .imageType = VK_IMAGE_TYPE_2D, .format = f, .extent = { w, h, 1 }, .mipLevels = 1, .arrayLayers = 1,
      .samples = 1, .tiling = VK_IMAGE_TILING_LINEAR, .usage = u }; VkImage i; VkMemoryRequirements r;
   ok(D(vkCreateImage)(dev, &ci, NULL, &i)); D(vkGetImageMemoryRequirements)(dev, i, &r); ok(D(vkBindImageMemory)(dev, i, mem(r), 0));
   VkImageViewCreateInfo vi = { VK_STRUCTURE_TYPE_IMAGE_VIEW_CREATE_INFO, .image = i, .viewType = VK_IMAGE_VIEW_TYPE_2D, .format = f, .subresourceRange = { VK_IMAGE_ASPECT_COLOR_BIT, 0, 1, 0, 1 } };
   VkImageView v; ok(D(vkCreateImageView)(dev, &vi, NULL, &v)); return v;
}
static const char *dump; static void note(const char *fmt, const char *a, int b, int c) { FILE *f = fopen(dump, "a"); fprintf(f, fmt, a, b, c); fclose(f); }

int main(int argc, char **argv) {
   dump = getenv("NEOS_DUMP"); must(dump && argc > 6);
   void *lib = dlopen(argv[1], RTLD_NOW); if (!lib) return fprintf(stderr, "%s\n", dlerror()), 1;
   gipa = (PFN_vkGetInstanceProcAddr)dlsym(lib, "vk_icdGetInstanceProcAddr");
   unsigned W = atoi(argv[3]), H = atoi(argv[4]);
   VkApplicationInfo app = { VK_STRUCTURE_TYPE_APPLICATION_INFO, .apiVersion = VK_API_VERSION_1_3 };
   VkInstanceCreateInfo ici = { VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO, .pApplicationInfo = &app }; ok(I(vkCreateInstance)(&ici, NULL, &inst));
   VkPhysicalDevice pd; uint32_t n = 1; ok(I(vkEnumeratePhysicalDevices)(inst, &n, &pd)); must(n == 1);
   float prio = 1; VkDeviceQueueCreateInfo q = { VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO, .queueCount = 1, .pQueuePriorities = &prio };
   VkPhysicalDeviceVulkan13Features v13 = { VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_3_FEATURES, .dynamicRendering = 1, .synchronization2 = 1 };
   VkDeviceCreateInfo dci = { VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO, .pNext = &v13, .queueCreateInfoCount = 1, .pQueueCreateInfos = &q }; ok(I(vkCreateDevice)(pd, &dci, NULL, &dev));

   const VkFormat fmt[] = { VK_FORMAT_B8G8R8A8_UNORM, VK_FORMAT_R8_UNORM, VK_FORMAT_R32G32_SFLOAT, VK_FORMAT_R16G16B16A16_SFLOAT };
   VkImageView target[4], tex[4]; VkSampler smp[2];
   note("note %s %d %d\n", "targets", 0, 0);
   for (int i = 0; i < 4; i++) target[i] = image(fmt[i], W, H, VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT | VK_IMAGE_USAGE_SAMPLED_BIT);
   note("note %s %d %d\n", "textures", 0, 0);
   for (int i = 0; i < 4; i++) tex[i] = image(fmt[i], W, H, VK_IMAGE_USAGE_SAMPLED_BIT);
   for (int i = 0; i < 2; i++) { VkFilter k = i ? VK_FILTER_LINEAR : VK_FILTER_NEAREST;
      VkSamplerCreateInfo si = { VK_STRUCTURE_TYPE_SAMPLER_CREATE_INFO, .magFilter = k, .minFilter = k, .addressModeU = VK_SAMPLER_ADDRESS_MODE_CLAMP_TO_EDGE, .addressModeV = VK_SAMPLER_ADDRESS_MODE_CLAMP_TO_EDGE, .addressModeW = VK_SAMPLER_ADDRESS_MODE_CLAMP_TO_EDGE };
      ok(D(vkCreateSampler)(dev, &si, NULL, &smp[i])); }
   note("note %s %d %d\n", "corners", 0, 0); VkBuffer corners = buffer(32, VK_BUFFER_USAGE_VERTEX_BUFFER_BIT);
   note("note %s %d %d\n", "quads", 0, 0); VkBuffer quads = buffer(1 << 20, VK_BUFFER_USAGE_VERTEX_BUFFER_BIT);
   note("note %s %d %d\n", "other", 0, 0);

   /* eight textures: of each format one read from point to point and one read between its points */
   VkDescriptorSetLayoutBinding lb[8]; for (int i = 0; i < 8; i++) lb[i] = (VkDescriptorSetLayoutBinding){ i, VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER, 1, VK_SHADER_STAGE_FRAGMENT_BIT };
   VkDescriptorSetLayoutCreateInfo li = { VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO, .bindingCount = 8, .pBindings = lb }; VkDescriptorSetLayout sl; ok(D(vkCreateDescriptorSetLayout)(dev, &li, NULL, &sl));
   VkDescriptorPoolSize ps = { VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER, 8 };
   VkDescriptorPoolCreateInfo pi = { VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO, .maxSets = 1, .poolSizeCount = 1, .pPoolSizes = &ps }; VkDescriptorPool pool; ok(D(vkCreateDescriptorPool)(dev, &pi, NULL, &pool));
   VkDescriptorSetAllocateInfo sa = { VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO, .descriptorPool = pool, .descriptorSetCount = 1, .pSetLayouts = &sl }; VkDescriptorSet set; ok(D(vkAllocateDescriptorSets)(dev, &sa, &set));
   for (int i = 0; i < 8; i++) { VkDescriptorImageInfo ii = { smp[i / 4], tex[i % 4], VK_IMAGE_LAYOUT_GENERAL };
      VkWriteDescriptorSet w = { VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET, .dstSet = set, .dstBinding = i, .descriptorCount = 1, .descriptorType = VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER, .pImageInfo = &ii }; D(vkUpdateDescriptorSets)(dev, 1, &w, 0, NULL); }
   VkPushConstantRange pr = { VK_SHADER_STAGE_VERTEX_BIT | VK_SHADER_STAGE_FRAGMENT_BIT, 0, 192 };
   VkPipelineLayoutCreateInfo pl = { VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO, .setLayoutCount = 1, .pSetLayouts = &sl, .pushConstantRangeCount = 1, .pPushConstantRanges = &pr }; VkPipelineLayout lay; ok(D(vkCreatePipelineLayout)(dev, &pl, NULL, &lay));
   VkCommandPoolCreateInfo cpi = { VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO }; VkCommandPool cp; ok(D(vkCreateCommandPool)(dev, &cpi, NULL, &cp));

   char name[32][32]; for (int i = 5; i < argc; i++) must(sscanf(argv[i], "%31[^:]", name[i - 5]) == 1);
   VkShaderModule vs = module(argv[2], name[0]);
   uint32_t k[48]; for (int i = 0; i < 48; i++) k[i] = 0xc0de0000 + i;
   for (int s = 1; s < argc - 5; s++) {
      VkShaderModule fs = module(argv[2], name[s]);
      for (int c = 0; c < 5; c++) {                      /* each format a picture is drawn in; the first also laid over what is there */
         int f = c == 4 ? 0 : c, over = c == 4; if (f == 1) continue;
         VkPipelineShaderStageCreateInfo st[2] = { { VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO, .stage = VK_SHADER_STAGE_VERTEX_BIT, .module = vs, .pName = "main" }, { VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO, .stage = VK_SHADER_STAGE_FRAGMENT_BIT, .module = fs, .pName = "main" } };
         VkVertexInputBindingDescription vb[2] = { { 0, 8, VK_VERTEX_INPUT_RATE_VERTEX }, { 1, 64, VK_VERTEX_INPUT_RATE_INSTANCE } };
         VkVertexInputAttributeDescription va[5] = { { 0, 0, VK_FORMAT_R32G32_SINT, 0 } }; for (int i = 1; i < 5; i++) va[i] = (VkVertexInputAttributeDescription){ i, 1, VK_FORMAT_R32G32B32A32_SINT, (i - 1) * 16 };
         VkPipelineVertexInputStateCreateInfo vi = { VK_STRUCTURE_TYPE_PIPELINE_VERTEX_INPUT_STATE_CREATE_INFO, .vertexBindingDescriptionCount = 2, .pVertexBindingDescriptions = vb, .vertexAttributeDescriptionCount = 5, .pVertexAttributeDescriptions = va };
         VkPipelineInputAssemblyStateCreateInfo ia = { VK_STRUCTURE_TYPE_PIPELINE_INPUT_ASSEMBLY_STATE_CREATE_INFO, .topology = VK_PRIMITIVE_TOPOLOGY_TRIANGLE_STRIP };
         VkViewport vp = { 0, 0, W, H, 0, 1 }; VkRect2D sc = { { 0, 0 }, { W, H } };
         VkPipelineViewportStateCreateInfo vw = { VK_STRUCTURE_TYPE_PIPELINE_VIEWPORT_STATE_CREATE_INFO, .viewportCount = 1, .pViewports = &vp, .scissorCount = 1, .pScissors = &sc };
         VkPipelineRasterizationStateCreateInfo rs = { VK_STRUCTURE_TYPE_PIPELINE_RASTERIZATION_STATE_CREATE_INFO, .polygonMode = VK_POLYGON_MODE_FILL, .lineWidth = 1 };
         VkPipelineMultisampleStateCreateInfo ms = { VK_STRUCTURE_TYPE_PIPELINE_MULTISAMPLE_STATE_CREATE_INFO, .rasterizationSamples = 1 };
         VkPipelineColorBlendAttachmentState ba = { over, VK_BLEND_FACTOR_ONE, VK_BLEND_FACTOR_ONE_MINUS_SRC_ALPHA, VK_BLEND_OP_ADD, VK_BLEND_FACTOR_ONE, VK_BLEND_FACTOR_ONE_MINUS_SRC_ALPHA, VK_BLEND_OP_ADD, 15 };
         VkPipelineColorBlendStateCreateInfo cb = { VK_STRUCTURE_TYPE_PIPELINE_COLOR_BLEND_STATE_CREATE_INFO, .attachmentCount = 1, .pAttachments = &ba };
         VkPipelineRenderingCreateInfo ri = { VK_STRUCTURE_TYPE_PIPELINE_RENDERING_CREATE_INFO, .colorAttachmentCount = 1, .pColorAttachmentFormats = &fmt[f] };
         VkGraphicsPipelineCreateInfo gp = { VK_STRUCTURE_TYPE_GRAPHICS_PIPELINE_CREATE_INFO, .pNext = &ri, .stageCount = 2, .pStages = st, .pVertexInputState = &vi, .pInputAssemblyState = &ia, .pViewportState = &vw, .pRasterizationState = &rs, .pMultisampleState = &ms, .pColorBlendState = &cb, .layout = lay };
         VkPipeline p; ok(D(vkCreateGraphicsPipelines)(dev, VK_NULL_HANDLE, 1, &gp, NULL, &p));
         VkCommandBufferAllocateInfo ca = { VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO, .commandPool = cp, .commandBufferCount = 1 }; VkCommandBuffer b; ok(D(vkAllocateCommandBuffers)(dev, &ca, &b));
         VkCommandBufferBeginInfo bi = { VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO }; ok(D(vkBeginCommandBuffer)(b, &bi));
         VkRenderingAttachmentInfo at = { VK_STRUCTURE_TYPE_RENDERING_ATTACHMENT_INFO, .imageView = target[f], .imageLayout = VK_IMAGE_LAYOUT_GENERAL, .loadOp = VK_ATTACHMENT_LOAD_OP_LOAD, .storeOp = VK_ATTACHMENT_STORE_OP_STORE };
         VkRenderingInfo rn = { VK_STRUCTURE_TYPE_RENDERING_INFO, .renderArea = sc, .layerCount = 1, .colorAttachmentCount = 1, .pColorAttachments = &at }; D(vkCmdBeginRendering)(b, &rn);
         D(vkCmdBindPipeline)(b, VK_PIPELINE_BIND_POINT_GRAPHICS, p);
         VkBuffer bs[2] = { corners, quads }; VkDeviceSize bo[2] = { 0, 0 }; D(vkCmdBindVertexBuffers)(b, 0, 2, bs, bo);
         D(vkCmdBindDescriptorSets)(b, VK_PIPELINE_BIND_POINT_GRAPHICS, lay, 0, 1, &set, 0, NULL);
         D(vkCmdPushConstants)(b, lay, pr.stageFlags, 0, 192, k);
         D(vkCmdDraw)(b, 4, 0x1122, 0, 0x3344);
         D(vkCmdEndRendering)(b);
         /* what has to happen before a picture that was drawn is read */
         VkMemoryBarrier2 mb = { VK_STRUCTURE_TYPE_MEMORY_BARRIER_2, .srcStageMask = VK_PIPELINE_STAGE_2_COLOR_ATTACHMENT_OUTPUT_BIT, .srcAccessMask = VK_ACCESS_2_COLOR_ATTACHMENT_WRITE_BIT, .dstStageMask = VK_PIPELINE_STAGE_2_FRAGMENT_SHADER_BIT, .dstAccessMask = VK_ACCESS_2_SHADER_SAMPLED_READ_BIT };
         VkDependencyInfo di = { VK_STRUCTURE_TYPE_DEPENDENCY_INFO, .memoryBarrierCount = 1, .pMemoryBarriers = &mb }; D(vkCmdPipelineBarrier2)(b, &di);
         note("pipe %s %d %d\n", name[s], f, over); ok(D(vkEndCommandBuffer)(b));
      }
   }
   /* what every buffer holds now */
   FILE *in = fopen(dump, "r"), *out = fopen(dump, "a"); char *line = NULL; size_t cap = 0; long end = ftell((fseek(out, 0, SEEK_END), out));
   while (ftell(in) < end && getline(&line, &cap, in) > 0) { unsigned long long a, z; void *ptr;
      if (sscanf(line, "bo %llx %llx %p", &a, &z, &ptr) != 3) continue;
      uint32_t *w = ptr; size_t m = z / 4; while (m && !w[m - 1]) m--; if (!m) continue;
      fprintf(out, "mem %llx", a); for (size_t i = 0; i < m; i++) fprintf(out, " %x", w[i]); fprintf(out, "\n"); }
   fclose(out); return 0;
}
